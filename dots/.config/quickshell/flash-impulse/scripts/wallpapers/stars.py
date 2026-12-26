"""Preserve the Unity skybox faces in a sparse, mip-friendly RGB texture."""
from __future__ import annotations

import numpy as np
from PIL import Image

# Keep in sync with starField in super.glsl. Each 8x8 cell has a two-pixel
# gutter from its real neighbours. All page boundaries line up at mip 0..2.
CELL = 8
PAD = 2
PAGE = CELL + 2 * PAD
COLUMNS = 128


def atlas(faces, side, count):
    cells = side // CELL
    if side < CELL or count < 1 or side % CELL or cells * count > COLUMNS * PAGE:
        raise ValueError("Unexpected skybox dimensions")
    start = (cells + PAGE - 1) // PAGE
    data = np.zeros((256 * PAGE, COLUMNS * PAGE, 3), dtype=np.uint8)
    tiles = data.reshape(256, PAGE, COLUMNS, PAGE, 3).swapaxes(1, 2)
    slot = start * COLUMNS
    found = 0
    for face, pixels in enumerate(faces):
        if face >= count or pixels.shape != (side, side, 3):
            raise ValueError("Unexpected skybox face")
        padded = np.pad(pixels, ((PAD, PAD), (PAD, PAD), (0, 0)), mode="edge")
        pages = np.lib.stride_tricks.sliding_window_view(padded, (PAGE, PAGE), axis=(0, 1))
        pages = pages[::CELL, ::CELL].transpose(0, 1, 3, 4, 2)
        y, x = np.nonzero(pages.any(axis=(2, 3, 4)))
        if slot + len(x) > 256 * COLUMNS:
            raise ValueError("Too many skybox pages")
        row, col = divmod(np.arange(slot, slot + len(x)), COLUMNS)
        # Red and green are exact byte coordinates. A zero row denotes
        # black space and needs no second texture read in the shader.
        data[y, face * cells + x, 0] = col
        data[y, face * cells + x, 1] = row
        tiles[row, col] = pages[y, x]
        slot += len(x)
        found += 1
    if found != count:
        raise ValueError("Missing skybox face")
    return data[:((slot + COLUMNS - 1) // COLUMNS) * PAGE]


def export(assets, folder):
    target = folder / "stars.png"
    if "skybox" in assets.textures:
        # Filament uses a single plane rather than a rotating Unity cube.
        assets.image("skybox").convert("RGB").save(target)
        return 0
    # StarSkybox04 binds front, back, +X, -X, up and down in that order.
    # Saturn binds the same 4K face to all six, so store it just once.
    names = sorted(key for key in assets.textures if key.startswith("StarSkybox04"))
    if len(names) not in (1, 6) or names != [f"StarSkybox04{i + 1}" for i in range(len(names))]:
        raise ValueError("Unexpected skybox texture set")
    side = 4096 if len(names) == 1 else 2048
    pixels = (np.asarray(assets.image(k).convert("RGB")) for k in names)
    Image.fromarray(atlas(pixels, side, len(names))).save(target)
    return side
