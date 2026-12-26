# /// script
# requires-python = ">=3.12,<3.14"
# dependencies = [
#   "numpy>=2,<3", "pillow>=11,<14", "texture2ddecoder==1.0.6",
#   "unitypy==1.25.2", "moderngl==5.13.0", "meshopt==0.1.1",
# ]
# ///
"""Prepare native Flash-Impulse wallpapers from local APKs or port ZIPs."""
from __future__ import annotations

import argparse
import fcntl
import gc
import hashlib
import io
import json
import os
from pathlib import Path
import re
import sys
import tempfile
from zipfile import ZipFile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

from packages import fingerprint

CATALOG = json.loads((HERE / "catalog.json").read_text())
MAX_SIZE = 320 * 1024**2
NESTED = re.compile(r"system/priv-app/(SuperWallpaper[a-zA-Z]+)/\1\.apk")
COUNTS = {"earth": 5, "mars": 5, "moon": 5, "saturn": 6, "geometry": 2, "snowmountain": 7}
VERSION = 1


def read_package(path):
    # Immutable snapshot. A replacement at the input path during projection
    # must not change the bytes that were fingerprinted.
    if not path.is_file() or path.stat().st_size > MAX_SIZE:
        raise ValueError("Expected a regular APK or port ZIP up to 320 MiB")
    with path.open("rb") as stream:
        data = stream.read(MAX_SIZE + 1)
    if len(data) > MAX_SIZE:
        raise ValueError("Package too large")
    with ZipFile(io.BytesIO(data)) as outer:
        entries = outer.infolist()
        if len(entries) > 10000:
            raise ValueError("Too many package entries")
        nested = [f for f in entries if NESTED.fullmatch(f.filename)]
        if not nested:
            return data
        if len(nested) != 1 or nested[0].file_size > MAX_SIZE or nested[0].flag_bits & 1:
            raise ValueError("Expected one unencrypted wallpaper in the port")
        # No update-binary, overlay or install scripts are read.
        return outer.read(nested[0])


def identify(archive, sha):
    digest, files = fingerprint(archive)
    match = CATALOG.get(digest)
    if not match:
        raise ValueError(f"Unknown wallpaper data ({digest[:12]}). See docs/super-wallpapers.md")
    family = match["family"]
    label = match["builds"].get(sha, "Compatible " + sha[:10])
    key = family + "-" + digest[:12]
    return dict(family=family, key=key, builds=[label], count=COUNTS[family]), files, match["layout"]


def prepare(archive, files, layout, family, folder):
    if family == "moon":
        from import_moon import prepare as moon
        manifest = moon(archive, folder)
        (folder / "moon.json").write_text(json.dumps(manifest, indent=2) + "\n")
        return
    import bake
    from assets import Assets

    assets = Assets(archive, files, layout)
    projector = bake.Projector()
    try:
        if family in ("earth", "mars"):
            bake.planet(assets, projector, folder, family == "earth")
        else:
            renderer = {"snowmountain": bake.snowmountain, "saturn": bake.saturn,
                        "geometry": bake.glass}[family]
            renderer(assets, projector, folder)
    finally:
        projector.close()


def expected(family):
    if family in ("earth", "mars", "saturn"):
        yield "stars.png"
    for index in range(1, COUNTS[family] + 1):
        if family in ("earth", "mars", "saturn"):
            yield f"motion-{index}.json"
        for theme in ("light", "dark"):
            yield f"preview-{index}-{theme}.jpg"
            if family in ("earth", "mars"):
                yield f"approach-{index}-{theme}.jpg"
                yield f"site-{index}-{theme}.jpg"
            elif family == "geometry":
                yield f"glass-{index}-{theme}.png"
        if family in ("earth", "mars"):
            yield f"depth-{index}.jpg"
            yield f"feather-{index}.png"
            for part in range(max(1, index - 2) if family == "earth" else 1):
                yield f"land-{index}-{part}.mesh"
                for theme in ("light", "dark"):
                    yield f"land-{index}-{part}-{theme}.jpg"
        elif family in ("moon", "snowmountain"):
            yield f"site-{index}.jpg"
            if family == "snowmountain":
                yield f"sky-{index}.jpg"
                yield f"center-{index}.jpg"
                yield f"core-{index}.jpg"
                yield f"clouds-{index}.mesh"
                yield f"clouds-{index}.png"
    if family == "snowmountain":
        yield from (f"sheet-{i}.png" for i in (1, 3, 4, 5))
    if family == "geometry":
        yield from (f"disc-{i}.mesh" for i in range(1, 7))
    yield from {
        "moon": ["globe.jpg", "satellite.png", "moon.json"],
        "earth": ["world.jpg", "detail.jpg"],
        "mars": ["world.jpg", "detail.jpg"],
        "geometry": ["motion.json"],
        "saturn": ["world.jpg", "ring.png", "rocks.png", "rock.jpg", "rock-normal.jpg",
                   "rock-1.mesh", "rock-2.mesh", "dust.png", "dust-1.mesh", "dust-2.mesh"],
        "snowmountain": ["cloud.png", "depth.png", "ridge-0.mesh", "ridge-1.mesh", "motion.json",
                         "center-mask.png", "core-mask.png"]
    }[family]


def library(root):
    index = root / "library.json"
    if not index.exists():
        return {"version": VERSION, "packs": []}
    info = json.loads(index.read_text())
    if info.get("version") != VERSION or not isinstance(info.get("packs"), list):
        raise ValueError("Unsupported library version")
    return info


def install(root, pack, bake, force=False):
    root.mkdir(parents=True, exist_ok=True)
    family = pack["family"]
    dest = root.parent / "moon" if family == "moon" else root / pack["key"]
    with (root / ".lock").open("a") as lock, tempfile.TemporaryDirectory(dir=root) as tmp:
        fcntl.flock(lock, fcntl.LOCK_EX)
        info = library(root)
        packs = info["packs"]
        old = next((p for p in packs if p["key"] == pack["key"]), None)
        if old:
            pack["builds"] = sorted(set(old["builds"] + pack["builds"]), reverse=True)
        staging = Path(tmp)
        files = list(expected(family))
        if dest.is_symlink():
            raise ValueError("Refusing to write to a linked wallpaper folder")
        if force or not old or not all((dest / f).is_file() and (dest / f).stat().st_size for f in files):
            bake(staging)
            if not all((staging / f).is_file() and (staging / f).stat().st_size for f in files):
                raise ValueError("Incomplete wallpaper output")
            dest.mkdir(exist_ok=True)
            for name in files:
                os.replace(staging / name, dest / name)
        elif old == pack:
            return "Already installed"
        if old:
            packs.remove(old)
        packs.append(pack)
        packs.sort(key=lambda p: p["builds"][0], reverse=True)
        packs.sort(key=lambda p: p["family"])
        manifest = staging / "library.json"
        manifest.write_text(json.dumps(info, indent=2) + "\n")
        os.replace(manifest, root / "library.json")
        return "Installed"


def process(path, root, inspect=False, force=False):
    data = read_package(path)
    with ZipFile(io.BytesIO(data)) as archive:
        pack, files, layout = identify(archive, hashlib.sha256(data).hexdigest())
        name = f"{pack['family']} · {pack['builds'][0]} · {layout}"
        print(name, flush=True)
        if not inspect:
            result = install(root, pack, lambda tmp: prepare(archive, files, layout, pack["family"], tmp), force)
            print(f"{result} · {name}", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("package", type=Path, nargs="*")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--inspect", action="store_true", help="Identify local files without writing anything")
    mode.add_argument("--list", action="store_true", help="List installed packs")
    mode.add_argument("--force", action="store_true", help="Rebuild existing maps")
    args = parser.parse_args()
    os.umask(0o077)
    os.environ["OPENBLAS_NUM_THREADS"] = "1"
    data = Path(os.getenv("XDG_DATA_HOME") or Path.home() / ".local/share")
    root = data / "flash-impulse/wallpapers"
    if args.list:
        for pack in library(root)["packs"]:
            print(pack["key"], *pack["builds"], sep=" · ")
        return 0
    if not args.package:
        parser.error("Select one or more local APK or ZIP files")
    errors = 0
    for index, path in enumerate(args.package, 1):
        try:
            if len(args.package) > 1 and not args.inspect:
                print(f"Package {index}/{len(args.package)}", flush=True)
            process(path, root, args.inspect, args.force)
        except Exception as exc:
            # Each selection is independent, e.g. a folder of mixed releases.
            reason = " ".join(f"{path.name}: {exc}".splitlines())
            print(f"Import failed · {reason}", file=sys.stderr, flush=True)
            errors += 1
        finally:
            # Unity object readers and their environment reference each
            # other. Drop the previous archive before opening another.
            if not args.inspect:
                gc.collect()
    return int(bool(errors))


if __name__ == "__main__":
    sys.exit(main())
