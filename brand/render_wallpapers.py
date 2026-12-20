#!/usr/bin/env python3
"""Render Orbit from analytic ellipses, in strips to bound memory at 5K.

The same layers generate the editable light SVG and both desktop PNGs.
All coordinates, including the light fields, live in a 1600 x 1000 viewBox.
"""
from pathlib import Path
import numpy as np
from PIL import Image

BRAND = Path(__file__).resolve().parent
OUT = BRAND.parent / "dots/.config/quickshell/flash-impulse/assets/images"
SIZE = 5120, 3200

# Center, radii and rotation. The two tilted ellipses share the same axis.
OUTER = (1508, 421, 805, 564, -34)
INNER = (1485, 450, 420, 227, -34)
SUN = (733, 706, 222, 222, 0)
BLUE = (-75, 2078, 1565, 1565, 0)
SHAPES = {"sky": (), "sun": (SUN,), "orbit": (OUTER, INNER), "blue": (BLUE,)}


def layers(dark):
    # Each row paints a radial gradient through the named silhouette.
    # Optional last two hex digits give opacity for local reflected light.
    def colors(day, night):
        return (night if dark else day).split()

    yield "sky", (290, 214, 1410, 950, 15), [0, .55, 1], colors(
        "efeada e1dfca c4c6ae", "22272a 171c21 0c1017")
    yield "sky", (1320, 630, 760, 500, -34), [0, 1], colors(
        "efe5cc cfc8ac00", "27303c 10141c00")
    yield "sky", SUN[:2] + (491, 420, 0), [0, .6, 1], colors(
        "ffae59db ffa75947 ffa75900", "f2632da8 f7683024 f7683000")
    yield "sun", (790, 544, 340, 339, 0), [0, .26, .58, .82, 1], colors(
        "ff3707 ff500b ff9614 ffd266 ffbb64", "ff410d ff6615 ff9e26 ffcb68 e4661c")
    yield "sun", SUN, [0, .87, .98, 1], colors(
        "fff1b900 ffeed000 ffe4b551 fff7e2b0", "ff642600 ff692500 ff872d38 ffb44285")
    yield "orbit", OUTER, [0, .49, .68, .88, .98, 1], colors(
        "c5b292 ffedda e6d4bc f6ecda fff9ed fffdf6",
        "101216 373335 242427 323338 414247 515156")
    yield "orbit", (1435, 865, 600, 326, -21), [0, 1], colors(
        "fff9efcc fff5dd00", "5b48415e 4e3b3700")
    yield "orbit", (749, 748, 415, 524, -22), [0, .28, .63, 1], colors(
        "ff8310ff ffb44fc8 ffc45b40 ffd97e00", "ff6b0aff ff721798 f769252f ff721700")
    yield "orbit", (978, 991, 310, 96, 44), [0, 1], colors(
        "6534198c 61321e00", "090908d4 09090b00")
    yield "blue", BLUE, [0, .52, .82, .95, .993, 1], colors(
        "28445a 507999 7faaca 9fbed2 b8d4e3 d8e6ea",
        "0b131e 102136 203951 335571 517691 6991a9")
    yield "blue", (724, 718, 412, 132, 27), [0, .32, .73, 1], colors(
        "ffa138ff ffb579c3 ffceb448 ffe4d900", "ff761aff e56731ce f5662327 ff824400")
    yield "blue", (418, 671, 524, 185, 18), [0, 1], colors(
        "fff8ef4c fff7ed00", "bcc7ef22 bbc7ee00")


def distance(x, y, ellipse):
    cx, cy, rx, ry, degrees = ellipse
    angle = np.deg2rad(np.float32(degrees))
    c, s = np.cos(angle), np.sin(angle)
    u = (x - cx) * c + (y - cy) * s
    v = (y - cy) * c - (x - cx) * s
    return np.sqrt((u / rx) ** 2 + (v / ry) ** 2)


def strip(x, y, dark, scale):
    rgb = np.zeros((len(y), x.size, 3), np.float32)
    current = None
    for shape, ellipse, offsets, colors in layers(dark):
        if shape != current:
            current = shape
            coverage = 1
            for boundary in SHAPES[shape]:
                d = (distance(x, y, boundary) - 1) * min(boundary[2:4]) * scale
                # Antialias with a one-pixel ramp. The second contour is a hole.
                coverage *= np.clip(.5 + d if boundary == INNER else .5 - d, 0, 1)
        if not np.any(coverage):
            continue
        stops = np.array([list(bytes.fromhex(c.ljust(8, "f"))) for c in colors], np.float32)
        t = distance(x, y, ellipse)
        alpha = coverage * (np.interp(t, offsets, stops[:, 3]).astype(np.float32) / 255)
        for i in range(3):
            value = np.interp(t, offsets, stops[:, i]).astype(np.float32)
            rgb[:, :, i] += alpha * (value - rgb[:, :, i])
    return rgb


def render(dark, size=SIZE):
    w, h = size
    scale = w / 1600
    x = (np.arange(w, dtype=np.float32) + .5) / scale
    img = Image.new("RGB", size)
    rng = np.random.default_rng(7766)
    for start in range(0, h, 128):
        y = (np.arange(start, min(start + 128, h), dtype=np.float32)[:, None] + .5) / scale
        rgb = strip(x, y, dark, scale)
        # Shared, sub-code-value dither suppresses contour rings without chroma speckles.
        dither = rng.random((*rgb.shape[:2], 1), dtype=np.float32) - .5
        tile = np.clip(np.rint(rgb + dither), 0, 255).astype(np.uint8)
        img.paste(Image.fromarray(tile), (0, start))
    return img


def svg():
    def ellipse_path(ellipse):
        cx, cy, rx, ry, deg = ellipse
        angle = np.deg2rad(deg)
        x, y = rx * np.cos(angle), rx * np.sin(angle)
        arc = f"A{rx} {ry} {deg} 1 1"
        return f"M{cx+x:.5f} {cy+y:.5f} {arc} {cx-x:.5f} {cy-y:.5f} {arc} {cx+x:.5f} {cy+y:.5f}Z"

    yield f'<svg xmlns="http://www.w3.org/2000/svg" width="{SIZE[0]}" height="{SIZE[1]}" viewBox="0 0 1600 1000">'
    yield '  <title>Orbit · Flash-Impulse</title>'
    for i, (shape, ellipse, offsets, colors) in enumerate(layers(False)):
        cx, cy, rx, ry, angle = ellipse
        transform = f"translate({cx} {cy}) rotate({angle}) scale({rx} {ry})"
        yield f'  <radialGradient id="g{i}" gradientUnits="userSpaceOnUse" cx="0" cy="0" r="1" gradientTransform="{transform}">'
        for offset, color in zip(offsets, colors):
            opacity = int(color.ljust(8, "f")[6:], 16) / 255
            yield f'    <stop offset="{offset}" stop-color="#{color[:6]}" stop-opacity="{opacity:.5f}"/>'
        yield '  </radialGradient>'
        path = " ".join(map(ellipse_path, SHAPES[shape])) or "M0 0H1600V1000H0Z"
        yield f'  <path fill-rule="evenodd" fill="url(#g{i})" d="{path}"/>'
    yield '</svg>'


if __name__ == "__main__":
    (BRAND / "wallpaper.svg").write_text("\n".join(svg()) + "\n", encoding="utf-8")
    for night, suffix in [(False, ""), (True, "_dark")]:
        render(night).save(OUT / f"default_wallpaper{suffix}.png", compress_level=7)
