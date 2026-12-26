"""Bake Snow Mountain emitters once. Only numeric data reaches the GPU.

Each sky gets a single billboard batch. Relative ages and the source colour
ramps survive a session-lock handoff, including a transition interrupted
mid-flight. Reuse the scene seeds instead of asking Android for fresh ones.
"""
from __future__ import annotations

import hashlib
import json

import numpy as np
from PIL import Image

from camera import node_rotation
from scene_mesh import write

SCENE = "assets/SnowMountain/assets/scene/SnowMountain.scene"
SCENE_SHA256 = "7e20450d813b709314ff9cba111f84efce0e436b68a0709934e6c334322202e3"
RAMP = np.linspace(0, 1, 256)
SHEETS = (1, 3, 4, 5)


def channels(keys):
    time, values = zip(*keys)
    return np.column_stack([np.interp(RAMP, time, v) for v in np.array(values).T])


def unity(assets, phase):
    for link in assets.transforms[f"cloud{phase}"].m_Children:
        node = link.deref().read()
        obj = node.m_GameObject.deref().read()
        items = {o.component.deref().type.name: o.component.deref() for o in obj.m_Component}
        if "ParticleSystem" not in items:
            continue
        renderer = items["ParticleSystemRenderer"].read()
        material = renderer.m_Materials[0].deref().read()
        sheet = next((v.m_Texture.deref().peek_name() for k, v in material.m_SavedProperties.m_TexEnvs
                      if k == "_MainTex" and v.m_Texture.m_PathID), "")
        if sheet not in ("cl1", "cl3", "cl4", "cl5"):
            continue
        system = items["ParticleSystem"].read()
        start = system.InitialModule
        gradient = system.ColorModule.gradient.maxGradient
        colors = [getattr(gradient, f"key{i}") for i in range(8)]
        rgb = channels((getattr(gradient, f"ctime{i}") / 65535, [c.r, c.g, c.b])
                       for i, c in enumerate(colors[:gradient.m_NumColorKeys]))
        alpha = channels((getattr(gradient, f"atime{i}") / 65535, [c.a])
                         for i, c in enumerate(colors[:gradient.m_NumAlphaKeys]))
        tint = start.startColor.maxColor
        force = system.ForceModule
        size = system.SizeModule
        extent = system.ShapeModule.m_Scale

        def limits(curve):
            return (curve.minScalar if curve.minMaxState == 3 else curve.scalar, curve.scalar)

        def vector(v):
            return np.array((v.x, v.y, v.z))

        yield dict(sheet=int(sheet[-1]), seed=system.randomSeed or items["ParticleSystem"].path_id,
                   position=vector(node.m_LocalPosition), rotation=node_rotation(node),
                   scale=vector(node.m_LocalScale), axes=(-1, 1, 1), box=vector(extent) * .5,
                   count=start.maxNumParticles, rate=system.EmissionModule.rateOverTime.scalar,
                   life=limits(start.startLifetime), size=limits(start.startSize),
                   angle=limits(start.startRotation), spin=limits(system.RotationModule.curve)
                   if system.RotationModule.enabled else (0, 0), speed=limits(start.startSpeed),
                   force=[limits(getattr(force, c)) for c in "xyz"] if force.enabled else [(0, 0)]*3,
                   growth=tuple(k.value * size.curve.scalar for k in size.curve.maxCurve.m_Curve)
                   if size.enabled else (1, 1),
                   ramp=np.hstack((rgb, alpha)) * [tint.r, tint.g, tint.b, tint.a])


def filament_scene(archive):
    # Older texture-only fingerprints do not cover the scene graph. Pin
    # this one additional JSON resource independently before decoding it.
    info = archive.getinfo(SCENE)
    if info.file_size != 1159703:
        raise ValueError("Unknown Snow Mountain scene")
    raw = archive.read(info)
    if hashlib.sha256(raw).hexdigest() != SCENE_SHA256:
        raise ValueError("Unrecognised Snow Mountain scene")
    return json.loads(raw)["objects"]


def filament(objects, phase):
    def ref(obj):
        return objects[obj["REF_OBJECT"]]

    def keys(curve):
        return [ref(item) for item in ref(curve)["pKeyFrames"]]

    def limits(curve):
        c = ref(curve)
        low = keys(c["pMinCurve"])[0]["Data"]
        return (low, keys(c["pMaxCurve"])[0]["Data"] if c["Type"] == 1 else low)

    def vector(v):
        return np.array([v[axis] for axis in "xyz"])

    def color(c):
        g = ref(c)
        rgb = channels((k["offset"], vector(k["color"])) for k in ref(g["pMinGradient"])["points"])
        opacity = channels((k["Time"], [k["Data"]]) for k in keys(g["pMinAlphaCurve"]))
        return np.hstack((rgb, opacity))

    group = next(o for o in objects if o.get("name") == f"cloud{phase}")
    for item in group["children"]:
        node, system, renderer = map(ref, ref(item)["components"])
        source = ref(renderer["pMaterialEntities"][0])
        path = ref(source["ISourceMetadataList"][0])["Path"]
        if path not in {f"proj:assets/cloud{n}.matent" for n in SHEETS}:
            continue
        emitter = ref(system["Emitter"])
        mods = {m["Type"]: m for m in map(ref, system["evolvers"])}
        opts = system["Settings"]
        q = node["LocalRotation"]
        rotation = np.array([q[a] for a in "xyzw"])
        a = limits(emitter["pInitialRotation"])
        speed = limits(mods[3]["pRotationRate"]) if 3 in mods else (0, 0)
        curve = ref(mods[6]["pSize"]) if 6 in mods else None
        yield dict(sheet=int(path[-8]), seed=opts["manualSeed"], position=vector(node["LocalPosition"]),
                   rotation=rotation, scale=vector(node["LocalScale"]), axes=(-1, 1, -1),
                   box=vector(ref(emitter["pShape"])["Extents"]), count=opts["maxParticles"],
                   rate=limits(emitter["pEmissionRateOverTime"])[0], life=limits(emitter["pInitialLifetime"]),
                   size=limits(emitter["pInitialSize"]), angle=np.radians(a), spin=np.radians(speed),
                   speed=limits(emitter["pInitialSpeed"]),
                   force=[limits(v) for v in mods[2]["Force"]] if 2 in mods else [(0, 0)]*3,
                   growth=tuple(k["Data"] for k in keys(curve["pMinCurve"])) if curve else (1, 1),
                   ramp=color(emitter["pInitialColor"])[0] * color(mods[7]["pColor"]))


def batch(folder, index, emitters):
    name = f"clouds-{index}"
    ramps = [np.clip(e["ramp"], 0, 1) for e in emitters]
    Image.fromarray(np.rint(np.stack(ramps) * 255).astype(np.uint8)).save(folder / f"{name}.png")
    particles = []
    for j, e in enumerate(emitters):
        rng = np.random.default_rng(abs(e["seed"]))

        def draw(pair):
            return pair[0] + rng.random() * (pair[1] - pair[0])

        basis = e["rotation"]
        if basis.ndim == 1:
            x, y, z, w = basis
            skew = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]])
            basis = np.eye(3) + 2*(w*skew + skew @ skew)
        axes = np.array(e["axes"])
        transform = axes[:, None] * basis
        count = min(e["count"], round(e["rate"] * np.mean(e["life"])))
        for i in range(count):
            offset = rng.uniform(-1., 1., 3) * e["box"] * e["scale"]
            pos = axes * e["position"] + transform @ offset
            vel = transform[:, 2] * draw(e["speed"])
            force = transform @ [draw(pair) for pair in e["force"]]
            life = draw(e["life"])
            cycle = [(i + rng.random()) / count, life]
            growth = [(j + .5) / len(ramps), e["growth"][0], e["growth"][-1]]
            sprite = [draw(e["size"])*e["scale"][0], draw(e["angle"]), draw(e["spin"]), e["sheet"]]
            particles.append((pos, growth, cycle, vel, force, sprite))
    # The relative depth order is stable for these mountain views.
    particles.sort(key=lambda particle: particle[0][2])
    names = [b"attr_pos", b"attr_norm", b"attr_uv1", b"attr_textan", b"attr_binormal", b"attr_color"]
    data = [(key, np.repeat(values, 4, axis=0)) for key, values in zip(names, zip(*particles))]
    quad = np.array([[-.5,-.5], [.5,-.5], [.5,.5], [-.5,.5]])
    data.insert(2, (b"attr_uv0", np.tile(quad, (len(particles), 1))))
    faces = (np.arange(len(particles))[:,None] * 4 + [0,1,2, 0,2,3]).reshape(-1, 3)
    write(folder, name, faces, data, padding=48)
    return sorted({e["sheet"] for e in emitters})


def bake(assets, folder, phases):
    objects = None if assets.clips else filament_scene(assets.archive)
    for n in SHEETS:
        assets.image(f"cl{n}").save(folder / f"sheet-{n}.png")
    return [batch(folder, i, list(filament(objects, ph) if objects else unity(assets, ph)))
            for i, ph in enumerate(phases, 1)]
