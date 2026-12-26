"""Recognise the assets that will reach native decoders, independent of APK signing."""
from __future__ import annotations

import hashlib
import re
import struct

# A package is never installed or unpacked. In particular, code, Android UI,
# embedded scripts, shader binaries, sound and embedded URLs are not inputs.
UNITY = re.compile(r"assets/bin/Data/(?:data\.unity3d|[a-f0-9]{32}|"
                   r"sharedassets0\.assets(?:\.split\d+)?|level0)")
FILAMENT = re.compile(r"assets/(?:models/[^/]+\.filamesh|texture-compressed/[^/]+\.ktx|"
                      r"SnowMountain/assets/anim/(?:home|aod|lock)2(?:home|aod|lock)\.ani|"
                      r"textures/[\w/]+\.ktx|SnowMountain/library/(?:texture/[\w]+\.ktx|"
                      r"cloud/cl[1345]\.ktx|model/sgn/data/center\.001\.fmesh))")


def fingerprint(archive):
    """Only known byte streams are handed to UnityPy, Pillow and meshopt."""
    files = archive.infolist()
    if len(files) > 10000:
        raise ValueError("Too many entries in the APK")
    assets = {}
    total = 0
    for entry in files:
        name = entry.filename
        if not (UNITY.fullmatch(name) or FILAMENT.fullmatch(name)):
            continue
        total += entry.file_size
        if name in assets or entry.flag_bits & 1 or total > 384 * 1024**2:
            raise ValueError("Duplicate, encrypted or oversized wallpaper data")
        assets[name] = entry
    if not assets:
        raise ValueError("No supported wallpaper assets found")
    digest = hashlib.sha256()
    for name in sorted(assets):
        info = assets[name]
        digest.update(name.encode() + b"\0" + struct.pack("<Q", info.file_size))
        with archive.open(info) as fp:
            for block in iter(lambda: fp.read(1024 * 1024), b""):
                digest.update(block)
    return digest.hexdigest(), sorted(assets)
