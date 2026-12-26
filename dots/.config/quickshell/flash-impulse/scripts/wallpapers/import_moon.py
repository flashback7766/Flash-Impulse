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


# These three builds have identical lunar maps and meshes. The dedicated
# legacy entry point still authenticates the entire file before opening it.
PACKAGE_SHA256 = "12c942cf16dd914b1486548cdc5d2a9cb5767933b78f0cb9524581485f446fad"
OTHER_RELEASES = {
    "c458f94349bbeb429b39a7ded2893b254622080e4a74394547c8c0ec087bec58",
    "947eabb8fa8ba710a5d7c411e1b999b97708e5df7912a6d30e2784fa77bd3d58",
}
LAYOUT = 1
SITES = (1.02, 0.86, 0.86, 0.94, 1.14)


def verify(stream):
    digest = hashlib.sha256()
    for block in iter(lambda: stream.read(1024 * 1024), b""):
        digest.update(block)
    if digest.hexdigest() not in {PACKAGE_SHA256, *OTHER_RELEASES}:
        raise ValueError("Expected the Moon 2.6.557, 2.6.563 fix1 or 2.7.584 APK. See docs/moon.md.")
    stream.seek(0)


def texture(archive, prefix, size):
    import texture2ddecoder
    from PIL import Image

    data = archive.read(next(name for name in archive.namelist()
                             if name.startswith("assets/texture-compressed/" + prefix + "_")
                             and name.endswith(".ktx") and name.count("/") == 2))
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

    # Roll of each chart after the model's final Y-X-Z rotation, and
    # distance to its near surface. Match the default 16:10 desktop lens.
    roll, depth = ((-161.5, 6.08), (5.5, 5.20), (17.9, 5.37),
                   (-91.6, 5.60), (-56.2, 6.93))[index - 1]
    span = SITES[index - 1]
    focal = 1.07 * max(5.715026, 1.18 * np.hypot(1.6, 1) * np.sqrt(depth**2 - 1) / span)
    step = surface.width * (depth - 1) / (400 * span * focal)
    c, s = np.cos(np.radians(roll)) * step, np.sin(np.radians(roll)) * step
    mid = surface.width / 2
    # Downsample the crop after rotation to retain fine crater edges.
    matrix = (c/2, s/2, mid - 320*c - 200*s, -s/2, c/2, mid + 320*s - 200*c)
    tile = surface.transform((1280, 800), Image.Transform.AFFINE, matrix, Image.Resampling.BILINEAR)
    tile = tile.resize((640, 400), Image.Resampling.LANCZOS)
    rgb = np.asarray(tile, dtype=np.float32) / 255
    y, x = np.mgrid[-0.5:0.5:400j, -0.8:0.8:640j]
    shade = np.clip((x - 0.62 * y + 0.85) / 1.57, 0, 1)[..., None]
    shade = shade * shade * (3 - 2 * shade)
    day = (np.sqrt(rgb) * 0.93 + [0.17, 0.175, 0.18]) * ([1.01, 1, 0.97] + shade * [-0.07, -0.02, 0.06])
    night = rgb * [0.64, 0.70, 0.78] * (0.78 + 0.47 * shade) + [0.008, 0.015, 0.028]
    for name, image in (("light", day), ("dark", night)):
        vignette = 1 - (0.6 if name == "dark" else 0.09) * ((x/1.6)**2 + y**2)
        data = np.clip(image * vignette[..., None] * 255, 0, 255).astype("uint8")
        Image.fromarray(data).save(folder / f"preview-{index}-{name}.jpg", quality=91)


def satellite(archive, folder):
    """Bake the optional spacecraft's three rotation arcs into a small RGBA atlas.

    Each tile is depth-tested from the original 3D mesh. The shader handles
    the projection, trajectory, occlusion and sub-frame interpolation at runtime.
    No extra 3D engine or persistent video decoder is required by the shell.
    """
    import numpy as np
    from PIL import Image

    data = archive.read("assets/models/satellite_converted.filamesh")
    layout = struct.unpack_from("<16I", data, 40)
    count, size, short_indices, indices, _ = layout[11:]
    if (data[:8] != b"FILAMESH" or (count, short_indices, indices) != (1096, 1, 2142)
            or layout[0] != 2 or layout[7] != 20 * count or size != count * 24):
        raise ValueError("Unexpected satellite mesh")
    vertices = np.frombuffer(data, "<f2", count * 4, 104).reshape(-1, 4)[:, :3].astype(float)
    vertices[:, 0] *= -1
    uv = np.frombuffer(data, "<i2", count * 2, 104 + layout[7]).reshape(-1, 2) / 32767.0
    uv[:, 1] = 1 - uv[:, 1]
    faces = np.frombuffer(data, "<u2", indices, 104 + size).reshape(-1, 3)
    pixels = np.asarray(texture(archive, "satellite_basecolor", (1024, 1024)))
    tile = 128
    samples = tile * 2
    atlas = Image.new("RGBA", (12 * tile, 8 * tile))

    # Unit quaternions at the three waypoints and the resting orientation.
    rotations = np.array([
        [-.3464557, -.8431506, -.1117276, -.3957050],
        [-.3405987, -.8889816, -.1102629, -.2855632],
        [-.3782676, -.8477017, -.1188452, .3524078],
        [-.4507103, -.8115077, -.0876786, .3614249],
    ])
    keys = [0, 8, 80, 95]
    for i in range(96):
        leg = 0 if i < keys[1] else 1 if i < keys[2] else 2
        a, b = rotations[leg:leg + 2]
        f = (i - keys[leg]) / (keys[leg + 1] - keys[leg])
        angle = np.arccos(a @ b)
        q = (np.sin((1 - f) * angle) * a + np.sin(f * angle) * b) / np.sin(angle)
        v = vertices + 2 * np.cross(q[:3], np.cross(q[:3], vertices) + q[3] * vertices)
        v[:, 1] *= -1
        v = (v / .12 + .5) * samples - .5
        frame = np.zeros((samples, samples, 4), dtype=np.uint8)
        depth = np.full((samples, samples), np.inf)
        triangles = v[faces]
        lower = np.maximum(0, np.ceil(triangles.min(axis=1))).astype(int)
        upper = np.minimum(samples, np.floor(triangles.max(axis=1)) + 1).astype(int)
        normals = np.cross(triangles[:, 1] - triangles[:, 0], triangles[:, 2] - triangles[:, 0])
        normals /= np.maximum(1e-9, np.linalg.norm(normals, axis=1, keepdims=True))
        light = .52 + .76 * np.abs(normals @ [.72, .43, .54])
        for j, (p, b, c) in enumerate(triangles):
            x0, y0 = lower[j, :2]
            x1, y1 = upper[j, :2]
            if x1 <= x0 or y1 <= y0:
                continue
            dx, dy, dz = b - p
            ex, ey, ez = c - p
            det = dx * ey - dy * ex
            if abs(det) < 1e-7:
                continue
            x = np.arange(x0, x1) - p[0]
            y = np.arange(y0, y1)[:, None] - p[1]
            u = (x * ey - y * ex) / det
            w = (y * dx - x * dy) / det
            z = p[2] + u * dz + w * ez
            region = depth[y0:y1, x0:x1]
            mask = (u >= 0) & (w >= 0) & (u + w <= 1) & (z < region)
            if not mask.any():
                continue
            region[mask] = z[mask]
            st, end, tip = uv[faces[j]]
            coords = st + u[mask, None] * (end - st) + w[mask, None] * (tip - st)
            tx, ty = np.clip(coords * 1024, 0, 1023).astype(int).T
            rgb = pixels[ty, tx].copy()
            rgb[:, :3] = np.minimum(255, rgb[:, :3] * light[j])
            frame[y0:y1, x0:x1][mask] = rgb
        small = Image.fromarray(frame).resize((tile, tile), Image.Resampling.LANCZOS)
        atlas.paste(small, ((i % 12) * tile, (i // 12) * tile))
    atlas.save(folder / "satellite.png")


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
    print("Rendering spacecraft", flush=True)
    satellite(archive, folder)
    return {"version": LAYOUT, "sites": sites, "satellite": True}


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
