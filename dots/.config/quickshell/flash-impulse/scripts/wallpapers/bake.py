"""Prepare a bounded set of native Qt maps from the verified source data."""
from __future__ import annotations

import json
import numpy as np
from PIL import Image, ImageOps, ImageFilter

from preview import poster
from project import Projector, view
from tracks import geometry, mountain

SIZE = (4096, 2560)
PHASES = (1, 2, 4, 6, 7, 8, 9)
PALETTES = ("light", "dark")


def jpeg(im, path, size=None):
    if size and im.size != size:
        im = im.resize(size, Image.Resampling.LANCZOS)
    im.convert("RGB").save(path, quality=95, subsampling=0)


def previews(p, folder, shader, index, files, **options):
    for palette in PALETTES:
        tile = poster(p.context, folder, shader, [f.format(palette) for f in files],
                      index, palette == "dark", **options)
        tile.save(folder / f"preview-{index}-{palette}.jpg", quality=92)


# Mesh name, texture number and framing for the wide crop. Legacy Unity
# resources start with ice, whereas Filament starts with the coastal inlet.
EARTH = (
    ("polySurface4", 2, (.7, .1, 0.), 8, 76, 15.),
    ("land_scape3", 3, (2.7, 0., 0.), 83, 66, 16.4),
    ("polySurface26", 1, (-.7, 4.2, 0.), -31, 81, 20.),
    ("Earth4", 4, (-1.4, .17, .1), 78, 73, 4.75),
    ("Earth5", 5, (-.3, .25, .0), 5, 85, 3.65),
)
MARS = (6, 2, 3, 4, 5)


def earth_view(assets, index):
    key, old, center, azimuth, elevation, width = EARTH[index-1]
    filament = "land1" in assets.meshes
    mesh = assets.mesh(f"land{index}" if filament else key)
    points = view(mesh.xyz[:, [0, 2, 1]], center, azimuth, elevation, width, width / 1.6)
    groups = {1: (1,), 2: (0,), 3: (1,), 4: (0, 1), 5: (0, 1)}[index]

    def surfaces(dark):
        for group in groups:
            layer = 2 - group if index == 5 or index == 4 and not filament else group + 1
            if filament:
                name = f"land{index}_{layer if index >= 4 else 1}_" + ("night" if dark else "day")
            else:
                name = f"landscape{old}" + (f"_{layer}" if index >= 4 else "") + ("_n" if dark else "")
            # On the cove's second material alpha controls water reflections.
            # It isn't coverage. Discarding it would cut a hole in the beach.
            yield group, assets.image(name).convert("RGB")

    # Unity numbers the approach images in scene order, independently
    # of the landing material IDs (2, 3, 1, 4, 5).
    middle = f"land{index}_mid_" if filament else f"landmid{index}1"
    suffixes = ("day", "night") if filament else ("", "_n")
    return mesh, points, surfaces, [middle + suffix for suffix in suffixes]


def mars_view(assets, index):
    mesh = assets.mesh(f"land_scape{index}")
    color = "landscape" + str(MARS[index-1])
    # The original terrain texture and vertex heights share one UV chart.
    heights = mesh.xyz[:, 1]
    points = np.column_stack(((mesh.uv[:, 0] - .5) * 2.12,
                              (.5 - mesh.uv[:, 1]) * 3.392,
                              .96 - 1.92 * (heights - heights.min()) / np.ptp(heights)))

    def surfaces(dark):
        yield 0, assets.image(color + ("_n" if dark else "")).convert("RGB")

    return mesh, points, surfaces, [f"landsmid{index}1" + suffix for suffix in ("", "_n")]


def planet(assets, p, folder, earth):
    world = (4096, 2048)
    detail = (3072, 1536)
    if earth:
        modern = "earth_basecolor" in assets.textures
        jpeg(assets.image("earth_basecolor" if modern else "EarthDiffuse"), folder / "world.jpg", world)
        clouds = assets.image("earth_cloud" if modern else "EarthCloud").convert("L").resize(detail)
        lights = assets.image("earth_light" if modern else "earth_lights").convert("L").resize(detail)
        jpeg(Image.merge("RGB", (clouds, lights, lights)), folder / "detail.jpg")
    else:
        jpeg(assets.image("Mars8K"), folder / "world.jpg", world)
        jpeg(assets.image("Mars8K_N"), folder / "detail.jpg", detail)
    for index in range(1, 6):
        print(f"Projecting landing {index}/5", flush=True)
        mesh, points, surfaces, middle = (earth_view if earth else mars_view)(assets, index)
        for i, palette in enumerate(PALETTES):
            if earth:
                picture, depth = p.render(mesh, points, surfaces(bool(i)), SIZE)
            else:
                # Some UV islands have subpixel gaps. Use the continuous
                # albedo directly and project only the elevation into UV space.
                _, color = next(surfaces(bool(i)))
                picture = ImageOps.fit(color, SIZE, bleed=.5-.5/1.06)
                if not i:
                    _, depth = p.render(mesh, points, [(0, Image.new("RGB", (1, 1)))], (2048, 1280))
                del color
            jpeg(picture, folder / f"site-{index}-{palette}.jpg")
            if not i:
                depth.resize((2048, 1280)).save(folder / f"depth-{index}.jpg", quality=94)
            jpeg(assets.image(middle[i]), folder / f"approach-{index}-{palette}.jpg", (1280, 1280))
            del picture
        files = ["world.jpg", "detail.jpg", f"site-{index}-{{}}.jpg", f"depth-{index}.jpg",
                 f"approach-{index}-{{}}.jpg"]
        previews(p, folder, "planet", index, files, earth=earth)



def snowmountain(assets, p, folder):
    (folder / "motion.json").write_text(json.dumps(mountain(assets), separators=(",", ":")) + "\n")
    mesh = assets.mesh("center.001")
    xyz = mesh.xyz * [-1, 1, 1]
    points = view(xyz, (0, 0, -5.45), 180, 7, 31., 31. / 1.6)
    cloud = assets.image("cl1")
    side = cloud.width // 8
    cloud.crop((3*side, 3*side, 4*side, 4*side)).save(folder / "cloud.png")
    for i, phase in enumerate(PHASES, 1):
        print(f"Projecting mountain {i}/{len(PHASES)}", flush=True)
        textures = ((part, assets.image(f"{name}{phase}").convert("RGB"))
                    for part, name in enumerate(("center", "core")))
        picture, depth = p.render(mesh, points, textures, SIZE)
        if i == 1:
            silhouette = picture.getchannel("A")
            # Do not let the far plane pull the silhouette into the sky.
            low = depth.resize((96, 60)).filter(ImageFilter.GaussianBlur(4))
            relief = low.resize(depth.size, Image.Resampling.BILINEAR)
            Image.merge("RGB", (silhouette, relief, depth)).save(folder / "depth.png")
        jpeg(picture, folder / f"site-{i}.jpg")
        del picture, depth
        jpeg(assets.image(f"sky{phase}"), folder / f"sky-{i}.jpg", (1024, 1024))
        previews(p, folder, "mountain", i,
                 [f"site-{i}.jpg", "depth.png", f"sky-{i}.jpg", "cloud.png"])



def saturn(assets, p, folder):
    jpeg(assets.image("4k_saturn"), folder / "world.jpg")
    # Qt premultiplies transparent images. Store opacity as the blue channel
    # so the ring can cast a shadow as well as scatter reflected light.
    ring = assets.image("8k_saturn_ring").convert("RGBA")
    Image.merge("RGB", (ring.getchannel("R"), ring.getchannel("G"),
                        ring.getchannel("A"))).save(folder / "ring.png")
    rocks = assets.image("Stones").convert("RGBA")
    Image.merge("RGB", (rocks.convert("L"), rocks.getchannel("A"),
                        rocks.getchannel("B"))).save(folder / "rocks.png")
    jpeg(assets.image("StarSkybox041"), folder / "stars.jpg", (2048, 2048))
    for index in (1, 2, 3):
        previews(p, folder, "saturn", index, ["world.jpg", "ring.png", "rocks.png", "stars.jpg"])


def glass(assets, p, folder):
    rows = geometry(assets)
    (folder / "motion.json").write_text(json.dumps(rows, separators=(",", ":")) + "\n")
    for index in (1, 2):
        previews(p, folder, "geometry", index, [], frame=rows["home2lock"][0])
