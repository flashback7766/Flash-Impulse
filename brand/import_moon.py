# /// script
# requires-python = ">=3.10"
# dependencies = ["numpy>=1.26,<3", "pillow>=10,<14", "texture2ddecoder==1.0.6"]
# ///
"""Prepare Moon textures from the user's own offline package. No Android code is run."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import struct
import sys
import tempfile
import zipfile


# This layout is specific to the five sites and coordinate system of this release.
# Reject unknown archives before reading native-compressed texture data.
PACKAGE_SHA256 = "12c942cf16dd914b1486548cdc5d2a9cb5767933b78f0cb9524581485f446fad"
LAYOUT = 1
SITES = (1.02, 0.86, 0.86, 0.94, 1.14)


def verify(stream):
    digest = hashlib.sha256()
    for block in iter(lambda: stream.read(1024 * 1024), b""):
        digest.update(block)
    if digest.hexdigest() != PACKAGE_SHA256:
        raise ValueError("Expected the Moon 2.6.563-08071126-ogl-fix1 package. See brand/README.md.")
    stream.seek(0)


def texture(archive, prefix, size):
    import texture2ddecoder
    from PIL import Image

    data = archive.read(next(name for name in archive.namelist()
                             if name.startswith("assets/texture-compressed/" + prefix + "_")))
    fields = struct.unpack_from("<13I", data, 12)
    if (data[:12] != b"\xabKTX 11\xbb\r\n\x1a\n" or fields[0] != 0x04030201
            or fields[4] not in (0x93B7, 0x93D7) or fields[6:8] != size):
        raise ValueError("Unexpected texture layout")
    offset = 64 + fields[12]
    count, = struct.unpack_from("<I", data, offset)
    blocks = data[offset + 4:offset + 4 + count]
    if len(blocks) != size[0] * size[1] // 4:
        raise ValueError("Truncated ASTC mip level")
    rgba = texture2ddecoder.decode_astc(blocks, *size, 8, 8)
    return Image.frombytes("RGBA", size, rgba, "raw", "BGRA")


def chart(data, span, resolution):
    """Fit each patch to a tangent frame on the globe, once at import time."""
    import numpy as np

    # Filament FILAMESH v1, separate half4 positions and snorm16 UVs.
    flags, pos, _, _, _, _, _, tex, _, _, _, count = struct.unpack_from("<12I", data, 40)
    if data[:8] != b"FILAMESH" or flags != 2 or pos != 0 or tex != count * 20:
        raise ValueError("Unexpected surface mesh")
    xyz = np.frombuffer(data, "<f2", count * 4, 104).reshape(-1, 4)[:, :3].astype(float)
    xyz /= np.linalg.norm(xyz, axis=1, keepdims=True)
    uv = np.frombuffer(data, "<i2", count * 2, 104 + tex).reshape(-1, 2) / 32767.0
    uv[:, 1] = 1 - uv[:, 1]

    origin, right, _ = np.linalg.lstsq(
        np.column_stack((np.ones(count), uv - 0.5)), xyz, rcond=None)[0]
    origin /= np.linalg.norm(origin)
    right -= right.dot(origin) * origin
    right /= np.linalg.norm(right)
    down = np.cross(right, origin)
    basis = np.stack((right, down, origin))
    local = xyz @ basis.T

    # Fit a smooth inverse UV mapping. A regular mesh of bilinear cells
    # avoids building an extra full-resolution float map for every site.
    def terms(x, y):
        return np.stack([x ** i * y ** (n - i) for n in range(6) for i in range(n + 1)], axis=-1)

    matrix = terms(local[:, 0], local[:, 1])
    mapping = np.linalg.lstsq(matrix, uv, rcond=None)[0]
    residual = np.linalg.norm(matrix @ mapping - uv, axis=1)
    if np.percentile(residual, 95) > 0.003:
        raise ValueError("Surface coordinates do not match the globe")
    points = np.arange(0, resolution + 1, 64)
    grid = (points / resolution - 0.5) * span
    xy = terms(*np.meshgrid(grid, grid)) @ mapping * resolution
    cells = []
    for j, y in enumerate(points[:-1]):
        for i, x in enumerate(points[:-1]):
            corners = np.stack((xy[j, i], xy[j + 1, i], xy[j + 1, i + 1], xy[j, i + 1]))
            cells.append(((int(x), int(y), int(x + 64), int(y + 64)), tuple(corners.ravel())))
    # The renderer uses east, south, forward and a right-handed tangent basis.
    frame = (basis[:, [2, 1, 0]] * [1, -1, -1]).round(8).tolist()
    return cells, {"basis": frame, "span": span}


def previews(surface, folder, index):
    """Approximate the desktop crop in both palettes without running a shader in Settings."""
    import numpy as np
    from PIL import Image

    tile = surface.crop((640, 1168, 3456, 2928))
    tile.thumbnail((640, 400), Image.Resampling.LANCZOS)
    rgb = np.asarray(tile, dtype=np.float32) / 255
    y, x = np.mgrid[-0.5:0.5:400j, -0.8:0.8:640j]
    shade = np.clip((x - 0.62 * y + 0.85) / 1.57, 0, 1)[..., None]
    shade = shade * shade * (3 - 2 * shade)
    day = (np.sqrt(rgb) * 0.93 + [0.17, 0.175, 0.18]) * ([1.01, 1, 0.97] + shade * [-0.07, -0.02, 0.06])
    night = rgb * [0.64, 0.70, 0.78] * (0.78 + 0.47 * shade) + [0.008, 0.015, 0.028]
    for name, image in (("light", day), ("dark", night)):
        data = np.clip(image * 255, 0, 255).astype("uint8")
        Image.fromarray(data).save(folder / f"preview-{index}-{name}.jpg", quality=91)


def prepare(archive, folder):
    from PIL import Image

    globe = (8192, 4096)
    print("Preparing globe and crater normals", flush=True)
    albedo = texture(archive, "basecolor", globe).convert("L").resize((4096, 2048), Image.Resampling.LANCZOS)
    normals = texture(archive, "normal", globe).resize((4096, 2048), Image.Resampling.LANCZOS)
    # Three channels carry luminance and tangent-space normal XY. No
    # alpha, so Qt premultiplication cannot alter the normal vectors.
    Image.merge("RGB", (albedo, normals.getchannel("R"), normals.getchannel("G"))).save(
        folder / "globe.jpg", quality=97, subsampling=0)
    del normals, albedo
    sites = []
    for index, span in enumerate(SITES, 1):
        print(f"Projecting surface {index}/{len(SITES)}", flush=True)
        cells, site = chart(archive.read(f"assets/models/part{index}.filamesh"), span, 4096)
        # Composite at the edge in the shader. Keeping the unpremultiplied
        # RGB inside the chart avoids a dark fringe and lets Qt use scaled
        # JPEG decoding when the display needs a smaller mip chain.
        surface = texture(archive, f"part{index}", (4096, 4096)).convert("RGB")
        surface = surface.transform(surface.size, Image.Transform.MESH, cells, Image.Resampling.BICUBIC)
        surface.save(folder / f"site-{index}.jpg", quality=96, subsampling=0)
        previews(surface, folder, index)
        sites.append(site)
        del surface
    return {"version": LAYOUT, "sites": sites}


def install(package, directory):
    with package.open("rb") as source:
        verify(source)
        directory.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(dir=directory) as tmp, zipfile.ZipFile(source) as archive:
            staging = Path(tmp)
            info = prepare(archive, staging)
            for path in staging.iterdir():
                os.replace(path, directory / path.name)
            manifest = staging / "moon.json"
            manifest.write_text(json.dumps(info, indent=2) + "\n")
            os.replace(manifest, directory / manifest.name)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apk", type=Path)
    args = parser.parse_args()
    os.umask(0o077)
    os.environ["OPENBLAS_NUM_THREADS"] = "1"
    data = Path(os.getenv("XDG_DATA_HOME") or Path.home() / ".local/share")
    destination = data / "flash-impulse/moon"
    try:
        install(args.apk, destination)
    except (OSError, ValueError, ImportError, zipfile.BadZipFile) as exc:
        sys.exit(f"Moon import failed: {exc}")
    print(f"Installed at {destination}")


if __name__ == "__main__":
    main()
