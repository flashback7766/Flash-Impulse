"""Prepare a bounded set of native Qt maps from the verified source data."""
from __future__ import annotations

import json
import camera
import clouds
import stars
import numpy as np
from PIL import Image, ImageOps, ImageFilter

from preview import model_poster, poster
from project import Projector, view
from scene_mesh import cylinders, debris, export, summit
from tracks import geometry, mountain

SIZE = (4096, 2560)
PHASES = (1, 2, 4, 6, 7, 8, 9)
PALETTES = ("light", "dark")


def jpeg(im, path, size=None):
    if size and im.size != size:
        im = im.resize(size, Image.Resampling.LANCZOS)
    im.convert("RGB").save(path, quality=95, subsampling=0)


def previews(p, folder, shader, index, files, *, model=None, **options):
    for palette in PALETTES:
        tile = model_poster(folder, model, index, palette == "dark") if model else None
        if tile is None:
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
    groups = {1: (1,), 2: (0,), 3: (1,), 4: (0, 1), 5: (0, 1, 2)}[index]

    def surfaces(dark):
        for group in groups:
            layer = 2 - group if index == 5 or index == 4 and not filament else group + 1
            if group == 2:
                layer = 3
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
    world = (8192, 4096)
    detail = (4096, 2048)
    star_size = stars.export(assets, folder)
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
        track = camera.planet(assets, earth, index)
        track["starSize"] = star_size
        mesh, points, surfaces, middle = (earth_view if earth else mars_view)(assets, index)
        rig, rotation, scale = camera.landscape(assets, earth, index)
        # Preserve the camera-local pivot. Scaling the projected preview
        # instead would flatten the terrain and smear its outer edges.
        track["land"] = rig
        track["ground"] = camera.ground_motion(assets, index, rotation, track["filament"])
        xyz = (mesh.xyz @ rotation.T) * [scale, scale, -scale]
        (folder / f"motion-{index}.json").write_text(json.dumps(track, separators=(",", ":")) + "\n")
        projection = camera.landing_projection(xyz, track, index)
        groups = []

        def materials(dark, site=index):
            for part, (group, image) in enumerate(surfaces(dark)):
                name = f"land-{site}-{part}"
                if not dark:
                    groups.append(group)
                    export(folder, name, xyz, mesh.faces[group][:, ::-1], mesh.uv)
                jpeg(image, folder / f"{name}-{PALETTES[int(dark)]}.jpg")
                yield group, image

        def textures(palette):
            for part, group in enumerate(groups):
                with Image.open(folder / f"land-{index}-{part}-{palette}.jpg") as texture:
                    yield group, texture

        for i, palette in enumerate(PALETTES):
            if earth:
                picture, depth = p.render(mesh, points, materials(bool(i)), SIZE)
            else:
                # Some UV islands have subpixel gaps. Use the continuous
                # albedo directly and project only the elevation into UV space.
                _, color = next(materials(bool(i)))
                picture = ImageOps.fit(color, SIZE, bleed=.5-.5/1.06)
                if not i:
                    _, depth = p.render(mesh, points, [(0, Image.new("RGB", (1, 1)))], (2048, 1280))
                del color
            jpeg(picture, folder / f"site-{index}-{palette}.jpg")
            if not i:
                depth.resize((2048, 1280)).save(folder / f"depth-{index}.jpg", quality=94)
            quad = assets.image(middle[i])
            jpeg(quad, folder / f"approach-{index}-{palette}.jpg")
            if not i:
                # This is the source feather, distinct from the animated
                # opacity. Dropping it exposes a hard square during descent.
                quad.getchannel("A").resize((1024, 1024), Image.Resampling.LANCZOS).save(
                    folder / f"feather-{index}.png")
            del picture
            # Draw the actual landing pose on the importer's existing EGL
            # context, including perspective and pitch, even without Xwayland.
            tile, _ = p.render(mesh, projection, textures(palette), (1024, 640))
            tile.convert("RGB").save(folder / f"preview-{index}-{palette}.jpg", quality=92)



def snowmountain(assets, p, folder):
    track = mountain(assets)
    track["clouds"] = clouds.bake(assets, folder, PHASES)
    (folder / "motion.json").write_text(json.dumps(track, separators=(",", ":")) + "\n")
    mesh = assets.mesh("center.001")
    summit(mesh, folder)
    for name in ("center", "core"):
        # Red and green are alternate occlusion maps, selected by the
        # current lighting preset. They must remain in linear space.
        assets.image(name + "mask").convert("RGB").save(folder / (name + "-mask.png"))
    xyz = mesh.xyz * [-1, 1, 1]
    points = view(xyz, (0, 0, -5.45), 180, 7, 31., 31. / 1.6)
    cloud = assets.image("cl1")
    side = cloud.width // 8
    cloud.crop((3*side, 3*side, 4*side, 4*side)).save(folder / "cloud.png")
    for i, phase in enumerate(PHASES, 1):
        print(f"Projecting mountain {i}/{len(PHASES)}", flush=True)
        textures = []
        for part, name in enumerate(("center", "core")):
            im = assets.image(f"{name}{phase}").convert("RGB")
            # The central peak uses the complete source chart. The second
            # material is the far terrain, outside the focus of the scene.
            jpeg(im, folder / f"{name}-{i}.jpg")
            textures.append((part, im))
        picture, depth = p.render(mesh, points, textures, SIZE)
        if i == 1:
            silhouette = picture.getchannel("A")
            # Do not let the far plane pull the silhouette into the sky.
            low = depth.resize((96, 60)).filter(ImageFilter.GaussianBlur(4))
            relief = low.resize(depth.size, Image.Resampling.BILINEAR)
            Image.merge("RGB", (silhouette, relief, depth)).save(folder / "depth.png")
        jpeg(picture, folder / f"site-{i}.jpg")
        del picture, depth
        jpeg(assets.image(f"sky{phase}"), folder / f"sky-{i}.jpg")
        previews(p, folder, "mountain", i,
                 [f"site-{i}.jpg", "depth.png", f"sky-{i}.jpg", "cloud.png"], model=track)



def saturn(assets, p, folder):
    jpeg(assets.image("4k_saturn"), folder / "world.jpg")
    # Qt premultiplies transparent images. Store opacity as the blue channel
    # so the ring can cast a shadow as well as scatter reflected light.
    ring = assets.image("8k_saturn_ring").convert("RGBA")
    Image.merge("RGB", (ring.getchannel("R"), ring.getchannel("G"),
                        ring.getchannel("A"))).save(folder / "ring.png")
    rocks = assets.image("Stones").convert("RGBA")
    rocks.save(folder / "dust.png")
    jpeg(assets.image("Texture1Rock"), folder / "rock.jpg")
    jpeg(assets.image("Texture1Rock_n"), folder / "rock-normal.jpg")
    debris(assets, folder)
    Image.merge("RGB", (rocks.convert("L"), rocks.getchannel("A"),
                        rocks.getchannel("B"))).save(folder / "rocks.png")
    star_size = stars.export(assets, folder)
    for index in range(1, 7):
        track = camera.saturn(assets, index)
        track["starSize"] = star_size
        (folder / f"motion-{index}.json").write_text(json.dumps(track, separators=(",", ":")) + "\n")
        # The six distinct shots belong to the lock state. Using the
        # desktop endpoints would present four duplicate thumbnails.
        previews(p, folder, "saturn", index, ["world.jpg", "ring.png", "rocks.png", "stars.png"],
                 pose=track["lock2home"][0], stage=1., sky=track)


def glass(assets, p, folder):
    rows = geometry(assets)
    cylinders(assets, folder)
    # Each pane has its own projected reflection in each state. Keep
    # transparent borders. Qt samples premultiplied alpha at runtime.
    for palette in PALETTES:
        for variant in (1, 2):
            atlas = Image.new("RGBA", (1536, 2048))
            for col, state in enumerate(("AOD", "Lock", "Home")):
                for row, side in enumerate(("Left", "Right")):
                    key = ("F" if variant == 2 else "") + state + side
                    key += "_N" if palette == "dark" else ""
                    image = assets.image(key).convert("RGBA")
                    atlas.paste(image.resize((512, 1024), Image.Resampling.LANCZOS), (col*512, row*1024))
            atlas.save(folder / f"glass-{variant}-{palette}.png", compress_level=3)
    (folder / "motion.json").write_text(json.dumps(rows, separators=(",", ":")) + "\n")
    for index in (1, 2):
        previews(p, folder, "geometry", index, [], model=rows, frame=rows["home2lock"][0])
