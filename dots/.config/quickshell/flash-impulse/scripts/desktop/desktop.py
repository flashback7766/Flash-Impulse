#!/usr/bin/env python3
"""Local, read-only diagnostics and display profiles. Never store executable Lua."""
import collections
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
from datetime import datetime

HOME = Path.home()
STATE = Path(os.getenv("XDG_STATE_HOME", HOME / ".local/state")) / "flash-impulse"
CACHE = Path(os.getenv("XDG_CACHE_HOME", HOME / ".cache"))
PROFILES = STATE / "displays.json"


def run(*args):
    try:
        p = subprocess.run(args, capture_output=True, text=True, timeout=4)
        if not p.returncode:
            return p.stdout.strip()
    except (OSError, subprocess.TimeoutExpired):
        pass
    return ""


def diagnostics():
    groups = collections.defaultdict(list)
    for b in json.loads(run("hyprctl", "-j", "binds") or "[]"):
        if b["non_consuming"] or b["modmask"] == 0 or b["key"].lower().startswith("super_"):
            continue
        key = (b["modmask"], b["key"].upper() or str(b["keycode"]), b["submap"], b["release"])
        groups[key].append(b)
    conflicts = []
    for (mask, key, submap, release), items in groups.items():
        if len(items) < 2:
            continue
        # Global shortcuts with a guarded command-line fallback are intentional.
        if len(items) == 2 and {i["dispatcher"] for i in items} == {
                "HL.Dispatcher(global)", "HL.Dispatcher(exec_cmd)"} and key in {
                    "V", "PERIOD", "T", "S", "X", "R", "A", "PRINT", "DELETE"}:
            continue
        mods = [label for bit, label in [(64, "Super"), (4, "Ctrl"), (8, "Alt"), (1, "Shift")] if mask & bit]
        conflicts.append(" + ".join([*mods, key]) + " × " + str(len(items)))
    crashes = []
    reports = (CACHE / "hyprland").glob("hyprlandCrashReport*.txt")
    for path in sorted(reports, key=lambda p: p.stat().st_mtime, reverse=True)[:8]:
        text = path.read_text(errors="replace")[:64000]
        kind = ("libinput" if "libinput.so" in text else "EGL" if "EGL_BAD" in text
                else "Layout" if "DwindleAlgorithm" in text else "—")
        crashes.append(datetime.fromtimestamp(path.stat().st_mtime).strftime("%d.%m.%Y  %H:%M") + "   " + kind)
    gpu = []
    for card in Path("/sys/class/drm").glob("card[0-9]*/device"):
        if not re.fullmatch(r"card\d+", card.parent.name):
            continue
        model = run("lspci", "-s", card.resolve().name).split(": ")[-1] if ":" in card.resolve().name else ""
        busy = card / "gpu_busy_percent"
        gpu.append((model or (card / "driver").resolve().name) +
                   (" · " + busy.read_text().strip() + "%" if busy.is_file() else ""))
    events = run("journalctl", "-k", "-b", "-g", r"amdgpu.*(ring .* timeout|GPU reset|reset failed)", "-n", "3", "-o", "short-iso", "--no-pager")
    shell = run("qs", "-c", "flash-impulse", "ipc", "call", "desktop", "status")
    version = run("hyprctl", "-j", "version")
    try:
        compatible = subprocess.run(["qs", "--private-check-compat"], capture_output=True, timeout=4).returncode == 0
    except (OSError, subprocess.TimeoutExpired):
        compatible = False
    return dict(hypr=json.loads(version).get("version", "—") if version else "—",
                errors=run("hyprctl", "configerrors"), shell=shell or "—",
                qt=run("pkg-config", "--modversion", "Qt6Core"), compatible=compatible,
                qs=run("qs", "--version").split(" (")[0], gpu="\n".join(gpu),
                events=events, conflicts=conflicts, crashes=crashes,
                libinput=run("pkg-config", "--modversion", "libinput"),
                taps=json.loads(run("hyprctl", "-j", "getoption", "input:touchpad:tap_to_click") or "{}").get("bool"))


def identity(monitors):
    return json.dumps(sorted([m.get(k, "") for k in ("name", "make", "model", "serial")]
                             for m in monitors), separators=(",", ":"))


def snapshot(monitors):
    layout = []
    for m in monitors:
        if m.get("disabled"):
            layout.append(dict(output=m["name"], disabled=True))
            continue
        layout.append(dict(output=m["name"], disabled=False, x=m["x"], y=m["y"],
                           modeStr=f'{m["width"]}x{m["height"]}@{m["refreshRate"]:.2f}Hz',
                           scale=m["scale"], transform=m["transform"], vrr=int(m.get("vrr", 0)),
                           bitdepth=10 if "2101010" in m.get("currentFormat", "") else 8,
                           cm=m.get("colorManagementPreset") or "auto",
                           mirror="" if m.get("mirrorOf") in (None, "none") else m["mirrorOf"]))
    return layout


def validate(layout, monitors, primary):
    outputs = {m["name"] for m in monitors}
    if len(layout) != len(outputs) or {m["output"] for m in layout} != outputs:
        raise ValueError("Display set changed")
    active = {m["output"] for m in layout if not m.get("disabled") and not m.get("mirror")}
    if not active or (primary and primary not in active):
        raise ValueError("No usable primary display")
    rects = []
    for m in layout:
        if not re.fullmatch(r"[A-Za-z0-9_.:-]+", m["output"]):
            raise ValueError("Invalid display name")
        if m.get("disabled"):
            continue
        match = re.fullmatch(r"(\d+)x(\d+)@(\d+(?:\.\d+)?)(?:Hz)?", m["modeStr"])
        if not match or not re.fullmatch(r"[A-Za-z0-9_-]+", m.get("cm", "auto")):
            raise ValueError("Invalid mode")
        w, h, hz = map(float, match.groups())
        scale = m["scale"]
        if not (0.25 <= scale <= 8 and 1 <= hz <= 1000 and w and h
                and m["vrr"] in range(4) and m["transform"] in range(8)
                and m["bitdepth"] in (8, 10) and all(type(m[k]) is int for k in ("x", "y"))):
            raise ValueError("Invalid display properties")
        if m.get("mirror"):
            if m["mirror"] not in active:
                raise ValueError("Missing mirror source")
            continue
        if m["transform"] % 2:
            w, h = h, w
        x, y = m["x"], m["y"]
        r, b = x + round(w / scale), y + round(h / scale)
        if any(x < right and r > left and y < bottom and b > top for left, top, right, bottom in rects):
            raise ValueError("Displays overlap")
        rects.append((x, y, r, b))


def profiles(action, primary=""):
    monitors = json.loads(run("hyprctl", "-j", "monitors", "all") or "[]")
    if not monitors:
        raise ValueError("No outputs")
    key = identity(monitors)
    db = json.loads(PROFILES.read_text()) if PROFILES.exists() else {}
    now = snapshot(monitors)
    if action == "save":
        validate(now, monitors, primary)
        db[key] = dict(monitors=now, primary=primary)
    elif action == "forget":
        db.pop(key, None)
    if action in ("save", "forget"):
        STATE.mkdir(parents=True, exist_ok=True, mode=0o700)
        with tempfile.NamedTemporaryFile(mode="w", dir=STATE, delete=False) as tmp:
            json.dump(db, tmp, indent=2)
        os.replace(tmp.name, PROFILES)
    spec = db.get(key)
    if spec:
        validate(spec["monitors"], monitors, spec["primary"])
    return dict(key=key, names=" + ".join(sorted(m["name"] for m in monitors)), count=len(db),
                profile=spec, matches=bool(spec and now == spec["monitors"]))


if __name__ == "__main__":
    try:
        print(json.dumps(diagnostics() if sys.argv[1] == "diagnose" else profiles(*sys.argv[1:])))
    except (OSError, IndexError, TypeError, KeyError, ValueError) as e:
        print(json.dumps({"error": str(e)}))
        sys.exit(1)
