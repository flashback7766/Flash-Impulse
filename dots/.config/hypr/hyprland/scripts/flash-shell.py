#!/usr/bin/env python3
"""Run Flash-Impulse inside Hyprland's login session, where Polkit can identify it."""
from collections import deque
import fcntl
import os
from pathlib import Path
import subprocess as sp
import sys
import time

home = Path.home()
state = Path(os.getenv("XDG_STATE_HOME", home / ".local/state")) / "flash-impulse"
state.mkdir(mode=0o700, parents=True, exist_ok=True)
runtime = Path(os.environ["XDG_RUNTIME_DIR"]) / "hypr" / os.environ["HYPRLAND_INSTANCE_SIGNATURE"]
os.environ["PATH"] = str(home / ".local/bin") + ":" + os.environ["PATH"]
config = ["-c", "flash-impulse"]
agent = "hyprpolkitagent.service"


def call(*args):
    try:
        result = sp.run(args, capture_output=True, text=True, timeout=4)
        return result.stdout.strip() if result.returncode == 0 else None
    except (OSError, sp.TimeoutExpired):
        return None


def polkit(action):
    call("systemctl", "--user", action, agent)


def notify(message):
    call("notify-send", "-a", "Flash-Impulse", "Flash-Impulse", message)


def rebuild():
    if Path("/var/lib/pacman/db.lck").exists():
        return None
    if call("qs", "--private-check-compat") is not None:
        return True
    with (state / "rebuild.log").open("w") as log:
        job = sp.Popen([Path(__file__).with_name("rebuild-quickshell.sh")],
                       stdout=log, stderr=sp.STDOUT)
    return job


def running():
    return "Process ID:" in (call("qs", *config, "list") or "")


def restart():
    # Never kill a lock screen, a settings window, or another configuration.
    if call("qs", *config, "ipc", "call", "lock", "status") == "unlocked":
        if call("qs", *config, "ipc", "call", "desktop", "restart") == "ok":
            return
    if not running():
        supervise()
    else:
        notify("Restart unavailable while locked, authenticating or confirming a display.")


def supervise():
    lock = (runtime / "flash-shell.lock").open("w")
    try:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        return
    if running():
        return
    failures = deque()
    job = None
    checked = -121
    interval = 120
    while (runtime / ".socket.sock").exists():
        if len(failures) >= 4:
            notify("Shell recovery paused after repeated failures. Check the Quickshell log.")
            return
        polkit("stop")
        start = time.monotonic()
        try:
            # The bundled qs uses jemalloc. With a render thread per surface,
            # idle arenas otherwise hold old image and scene buffers indefinitely.
            # Background decay keeps reclamation off Qt's render path.
            shell_env = os.environ.copy()
            shell_env.setdefault("MALLOC_CONF", "background_thread:true,dirty_decay_ms:1200,muzzy_decay_ms:0,narenas:4")
            proc = sp.Popen(["qs", "-n", *config], env=shell_env)
        except OSError:
            polkit("start")
            raise
        for _ in range(24):
            if proc.poll() is not None:
                break
            time.sleep(.5)
            if call("qs", "ipc", "--pid", str(proc.pid), "call", "desktop", "polkit") == "ready":
                break
        else:
            polkit("start")
        while proc.poll() is None:
            if job and job.poll() is not None:
                interval = 3600 if job.returncode else 120
                checked = time.monotonic()
                notify("Qt rebuild ready. Restart widgets with Ctrl+Super+R." if not job.returncode
                       else "Qt rebuild failed. See flash-impulse/rebuild.log.")
                job = None
            if not job and time.monotonic() - checked > interval:
                check = rebuild()
                if check is not None:
                    checked = time.monotonic()
                    if check is not True:
                        job = check
            try:
                proc.wait(timeout=15 if job else 60)
            except sp.TimeoutExpired:
                continue
        if not call("hyprctl", "status"):
            return
        if proc.returncode != 42:
            polkit("start")
        now = time.monotonic()
        while failures and now - failures[0] > 90:
            failures.popleft()
        if proc.returncode != 42 or now - start < 2:
            failures.append(now)
            time.sleep(min(2 ** len(failures), 10))


if __name__ == "__main__":
    if "restart" in sys.argv:
        restart()
    else:
        supervise()
