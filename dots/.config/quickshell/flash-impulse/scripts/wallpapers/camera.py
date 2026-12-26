"""Offline camera sampling for Super Wallpaper's two planetary players.

Unity stores world-space camera presets on Main Camera. The newer Filament
Earth player keeps equivalent numeric parameters in EarthData. Positions
are left-handed (X right, Y up, Z forward) until the final view transform.
No Android code is loaded or run.
"""
from __future__ import annotations

import math
from struct import unpack_from

import numpy as np

from tracks import TRANSITIONS

# 2.7 EarthData. The Unity editions carry the same anchors as transforms.
EARTH_SITES = (
    (.6957, .7251, .175, 45.307),
    (-.3368, .4394, .8566, 25.521),
    (.225, 1.067, -.363, 68.188),
    (.8297, .7492, .27, 40.651),
    (.758, .79, .0993, 45.965),
)

# Local transforms of the five EarthData landscapes under the camera.
# These are independent of the geographical anchors on the rotating globe.
EARTH_TERRAIN = (
    (.04, .37, 5.87, 0, 99, -90),
    (.04, .37, 4.66, 0, 90, -90),
    (0, .37, 5.88, -8, 90, -90),
    (0, 0, 1.5, 0, 90, -90),
    (0, 0, 1.65, 0, 90, -90),
)

# EarthData's intermediate chart. This unit quad is parented to the land,
# with its own pivot, orientation and scale. In particular, the fourth
# chart has an oblique projection and cannot be sampled as a flat crop.
EARTH_QUADS = (
    (-.1, .65, .01, 90, 0, 90, 59.69, 59.69),
    (2.745, .93, 0, 90, 0, 90, 40.5, 39.59),
    (-.55, 6., .2, 90, 0, 90, 137., 140.),
    (-.04, 1.31, 0, 104.734, -90, 0, 4.8, 4.8),
    (-.08, 1.67, -.08, 90, 0, 90, 6.658, 5.702),
)


def landscape(assets, earth, site):
    key = ("earth" if earth else "mars") + str(site)
    if key in assets.transforms:
        node = assets.transforms[key]
        p = node.m_LocalPosition
        origin, basis = (p.x, p.y, p.z), node_rotation(node)
        quad = assets.transforms[key + "/Caver2"]
        q, size = quad.m_LocalPosition, quad.m_LocalScale
        offset = (q.x, q.y, q.z)
        axes = node_rotation(quad)
        width, height = size.x, size.y
    else:
        tr = EARTH_TERRAIN[site-1]
        origin, basis = tr[:3], rotation(*tr[3:])
        chart = EARTH_QUADS[site-1]
        offset, axes = chart[:3], rotation(*chart[3:6])
        width, height = chart[6:]
    scale = (.23 if site == 3 else .4) if earth else unpack_from("<f", assets.land_data[site], 100)[0]
    uv = basis @ axes[:, :2] / (np.array([width, -height]) * scale)
    rig = np.concatenate((origin, (basis @ offset) * scale, uv[:, 0], uv[:, 1]))
    return rig.round(8).tolist(), basis, scale


def ground_motion(assets, site, basis, modern):
    # Filament EarthData.getLandPitch and Unity LandscapeRotate.pitch.
    # The tiles already contain the base transform. Rotate about the
    # transformed local Z axis, converting the axis to Qt's handedness.
    pitch = (15. if site == 1 else 10.) if modern else unpack_from("<f", assets.land_data[site], 116)[0]
    axis = basis[:, 2] * [-1, -1, 1]
    if not (0 < pitch <= 45 and abs(np.linalg.norm(axis) - 1) < .001):
        raise ValueError("Invalid post-landing rotation")
    return [*axis.round(8).tolist(), pitch]


def landing_projection(xyz, track, site):
    """The settled ModelView camera for a 16:10 gallery tile on headless EGL."""
    axis = np.asarray(track["ground"][:3])
    pitch = np.radians(track["ground"][3]) * (1 - (1 - .75 / 60) ** 270)
    c, s = np.cos(pitch), np.sin(pitch)
    points = xyz*c + np.cross(axis, xyz)*s + np.outer(xyz @ axis, axis)*(1-c)
    points += np.array(track["land"][:3]) * [1, 1, -1]
    earth = track["kind"] == "earth"
    roll = -1 if earth and site == 5 else 1
    # ModelView.tangent at exactly 1024 × 640.
    fit = ((1., .95, 1., .90, .94) if earth else (1., 1., 1., 1., .81))[site-1]
    lens = np.tan(np.radians(track["fov"]) * .5) * fit
    x, y, z = points.T
    near, far = .04, 80.
    depth = (-(far+near)*z - 2*near*far) / (far-near)
    if earth and site == 4:
        return np.column_stack((x/lens, -y*1.6/lens, depth, -z))
    return np.column_stack((-roll*y/lens, -roll*x*1.6/lens, depth, -z))


def unit(v):
    return v / np.maximum(1e-9, np.linalg.norm(v, axis=-1, keepdims=True))


def rotation(x, y, z):
    """Basis columns after local Z, X and Y rotations, in degrees."""
    x, y, z = np.radians(np.broadcast_arrays(x, y, z))
    sx, sy, sz = np.sin([x, y, z])
    cx, cy, cz = np.cos([x, y, z])
    return np.stack((
        np.stack((cy*cz + sy*sx*sz, cx*sz, -sy*cz + cy*sx*sz), -1),
        np.stack((-cy*sz + sy*sx*cz, cx*cz, sy*sz + cy*sx*cz), -1),
        np.stack((sy*cx, -sx, cy*cx), -1),
    ), -1)


def mix(a, b, t):
    return a + (b - a) * t


def sat(t):
    return np.clip(t, 0, 1)


def spring(t, damping=.9, response=.85):
    frequency = 2 * np.pi / response
    decay = frequency * damping
    w = frequency * np.sqrt(1 - damping**2)
    return sat(1 - np.exp(-decay*t) * (np.cos(w*t) + decay/w*np.sin(w*t)))


def quad(t):
    u = np.minimum(t, 1 - t)
    return np.where(t < .5, 2*u*u, 1 - 2*u*u)


def frames(clip, key, seconds):
    clip["ms"][key] = round(seconds * 1000)
    return np.linspace(0, 1, round(seconds * 120) + 1)


def states(data, counts):
    offset = 0
    poses = {}
    width = 24 if counts[0] == 4 else 20
    for name, count in zip(("aod", "lock", "home"), counts):
        if unpack_from("<I", data, offset)[0] != count:
            raise ValueError("Unexpected camera preset count")
        offset += 4
        poses[name] = np.frombuffer(data, "<f4", count * width, offset).reshape(count, width).astype(float)
        offset += 4 * count * width
    return poses


def basis(eye, camera, globe, light, radius):
    # Transform camera and sun into the actual sphere's texture space.
    inv = np.swapaxes(globe, -1, -2)
    def local(v):
        return np.einsum("...ij,...j->...i", inv, v)
    axes = inv @ camera
    return [local(eye) / radius, axes[..., 0], axes[..., 1], axes[..., 2], local(light)]


def finish(cols):
    samples = np.column_stack(cols)
    if samples.shape[1] != 24 or not np.isfinite(samples).all():
        raise ValueError("Invalid sampled view")
    return samples.round(7).tolist()


def planet(assets, earth, site):
    kind = "earth" if earth else "mars"
    modern = not assets.clips and "earth_basecolor" in assets.textures
    if modern:
        presets = {
            "aod": np.array([-630., 0, 0, 0, 90, 0, 20, 300, 0, 20, -60, 0,
                             0, 0, -15, 0, 0, -15, .85, .5]),
            "lock": np.array([-161.6, -11, -71.5, 0, 90, 14.5, 45, -40, 0, 16.5, -73, 0,
                              0, 0, 0, 0, 0, 0, 1, 1]),
        }
        anchor = EARTH_SITES[site-1]
        pos, tilt = anchor[:3], anchor[3]
        horizontal, vertical, zoom = 25, 40, .3
    else:
        presets = {k: v[0] for k, v in states(assets.camera_data, (1, 1)).items()}
        node = assets.transforms[f"land{site}"].m_LocalPosition
        pos = node.x, node.y, node.z
        tilt = math.degrees(math.atan2(pos[1], math.hypot(pos[0], pos[2])))
        horizontal, vertical, zoom = unpack_from("<3f", assets.camera_data, 240)
    presets["home"] = np.array([-110., 0, 0, 0, 90, 0, 0, 90, 0, 0, 90, 0,
                                0, 0, -60, 0, 0, -60, 1, 1])
    # The default camera looks along +X. A landing must bring the site's
    # meridian to -X. Resolve the short arc only once at flight start.
    longitude = math.degrees(math.atan2(pos[2], pos[0])) - 180
    base_tilt = 29 if earth else 0
    land_time = 1. if modern else zoom + max(20 / horizontal, abs(tilt - base_tilt) / vertical)
    fade_in, fade_out = (.6, .95) if modern else unpack_from("<2f", assets.land_data[site], 120)
    speed = 2. if earth else assets.planet_speed
    clip = {"format": 2, "kind": kind, "ms": {}, "fov": 60. if modern else assets.cameras[0],
            "spin": speed, "tilt": tilt, "filament": modern, "arc": presets["aod"][0] * .004,
            "light": {k: v[6:20].tolist() for k, v in presets.items()}}
    if not modern:
        clip["sky"] = list(unpack_from("<3f", assets.camera_data, 168))
    for key in TRANSITIONS:
        src, dst = key.split("2")
        departing = src == "home"
        landing = dst == "home"
        seconds = land_time if landing else 1.3 if dst == "lock" else 1.5 if src == "lock" else 2. if modern else 1.
        t = frames(clip, key, seconds)
        a, b = presets[src], presets[dst]
        # Unity recalculates the layer boundaries for each departure.
        # EarthData retains the most recent landing thresholds.
        travel_time = land_time if modern else seconds
        start = 1 - zoom / travel_time
        fade = start + fade_in * zoom / travel_time
        end = start + fade_out * zoom / travel_time
        phase = t if landing else 1-t if departing else np.zeros_like(t)
        # HOME -> AOD is compressed into the first half of the Filament
        # animator. The remaining wall-clock time is an intentional hold.
        if key == "home2aod" and modern:
            t = sat(2*t)
            phase = 1 - t
        root = np.zeros_like(t)
        approach = sat((phase - start) / (fade - start)) - sat((phase - fade) / (end - fade))
        scale_min = .0001 / (.23 if site == 3 else .4) if earth else (
            unpack_from("<f", assets.land_data[site], 96)[0] / unpack_from("<f", assets.land_data[site], 100)[0])
        local = mix(scale_min, 1., sat((phase - start) / (1 - start)))
        if key == "lock2home":
            a1, a2 = sat(t/fade), sat(t/start)
            blend = np.column_stack((1 - np.cos(a1*np.pi/2), 1 - (1-a2)**4,
                                     1 - (1-a2)**2 if modern else spring(a2)))
            turn = sat(1.35*t)
            root = spring(a2)
            u = .5 - .5*np.cos(np.pi*sat(2*t/(start+fade)))
        elif key == "home2lock":
            p = 1 - np.sin(t*np.pi/2)
            blend = 1 - np.column_stack((1 - np.cos(sat(p/fade)*np.pi/2),
                                          1 - (1-sat(p/start))**4, spring(p/start)))
            u = sat((t+.1 - (1-start))/start)
            turn = 1 - p
            root = .5 + .5*np.cos(u*np.pi)
        elif key == "aod2home":
            u = spring(sat(2*t/(start+fade)))
            turn = 1 - (1-sat(1.2*t))**2
            blend = np.sin(sat(t/fade)*np.pi/2)[:, None]
            root = spring(sat(t/start))
        elif key == "home2aod":
            p = sat((t - (1-fade-.1))/(fade+.1))
            u = np.where(p < .5, 4*p**3, 1-4*(1-p)**3)
            turn, blend, root = u, u[:, None], 1-u
        else:
            u = spring(t)
            turn, blend = u, u[:, None]
        eye = mix(a[:3], b[:3], blend)
        yaw0 = 0 if modern else 100
        # The extra spin on wake follows the controller's reverse spring.
        # The idle longitude is deterministic when no previous turn exists.
        sweep = spring(1-t) * 100 + speed
        spin = np.r_[0, np.cumsum((sweep[:-1]+sweep[1:]) * np.diff(t) * .5 * seconds)]
        wake = yaw0 - 1.3 * spin[-1] / seconds
        if key == "aod2lock":
            yaw = yaw0 - spin
        elif key == "lock2aod":
            yaw = wake - spin
        elif departing:
            # The land remains aligned through the close-up. Once the
            # globe is visible its independent rotation takes over.
            active = 1. if modern and key == "home2aod" else seconds
            yaw = longitude - speed * active * np.maximum(0, t - (1-start))
            if key == "home2lock":
                eye += presets["aod"][:3]*.04*np.sin(np.pi*(1-(1-t)**2))[:, None]
        else:
            initial = yaw0 if "aod" in key else wake
            delta = (longitude - initial + 180) % 360 - 180
            yaw = initial + delta * u
            # SceneCamera evaluates the yaw-dependent lock-to-home boom
            # with the player's live longitude, including any idle spin.
        aod = (1-turn if src == "aod" else turn if dst == "aod" else np.zeros_like(t))
        camera = rotation(*mix(a[3:6], b[3:6], turn[:, None]).T)
        globe = rotation(0 if earth else -20*(1-root), 0, mix(base_tilt, tilt, root))
        sun = reference_light(a, b, turn)
        parts = basis(eye, camera, globe, sun, 100)
        clip[key] = finish(parts + [np.full_like(t, clip["fov"]), approach, local,
                                    phase, np.full_like(t, fade), aod, root, u, yaw])
    return clip



def reference_light(a, b, u):
    # A reference direction for static posters. The live player resolves
    # both sun transforms against local time at each state change.
    def rotate(i):
        x, y = a[i:i+3], b[i:i+3]
        return rotation(*(x + ((y-x+180) % 360-180) * u[:, None]).T)
    return -(rotate(12) @ rotate(6))[..., 2]


def node_rotation(transform):
    q = transform.m_LocalRotation
    x, y, z, w = q.x, q.y, q.z, q.w
    return np.array([
        [1-2*(y*y+z*z), 2*(x*y-z*w), 2*(x*z+y*w)],
        [2*(x*y+z*w), 1-2*(x*x+z*z), 2*(y*z-x*w)],
        [2*(x*z-y*w), 2*(y*z+x*w), 1-2*(x*x+y*y)],
    ])


def saturn(assets, site):
    """Sample the Saturn camera rig, including the moving LookRotation aim."""
    shots = states(assets.camera_data, (4, 6, 2))
    # On Android the view may be selected at random. Stable pairs expose
    # all six lock shots, all four AOD poses and both landing positions.
    location = int(site == 2 or site > 4)
    presets = {"aod": shots["aod"][(site-1) % 4], "lock": shots["lock"][site-1],
               "home": shots["home"][location]}
    tints = np.frombuffer(assets.ring_data, "<f4", 12).reshape(3, 4)
    lengths = {"lock": 350., "home": 100.}
    clip = {"format": 2, "kind": "saturn", "ms": {}, "fov": assets.cameras[0]}
    globe = node_rotation(assets.transforms["Saturn"]) @ node_rotation(assets.transforms["Sphere"])
    clip["light"] = {k: v[6:20].tolist() for k, v in presets.items()}
    clip["sphere"] = globe.T.flatten().round(7).tolist()
    clip["effect"] = location + 1
    clip["sky"] = list(unpack_from("<3f", assets.camera_data, 1164))
    for key in TRANSITIONS:
        src, dst = key.split("2")
        a, b = presets[src], presets[dst]
        seconds = {"aod2home": 1.6, "aod2lock": 1.3, "lock2home": 1.6,
                   "lock2aod": 1., "home2aod": 1.4, "home2lock": 1.6}[key]
        t = frames(clip, key, seconds)
        if dst == "lock":
            u = spring(t, .95, .99)
        elif dst == "home":
            u = quad(np.sin(t*np.pi/2))
        else:
            u = quad(t)
        view_a, view_b = rotation(*a[3:6]), rotation(*b[3:6])
        eye = mix(a[:3], b[:3], u[:, None])
        # Interpolate the look-at point and up vector independently. SLERP
        # of the camera itself sweeps past the rings on the rolled shots.
        v = u
        if dst == "lock" and site == 4:
            v = .5 - .5*np.cos((.5 - .5*np.cos(t*np.pi))*np.pi)
        # AOD looks at the centre of the globe. The lock and desktop
        # cameras build their targets 350 and 100 units along local +Z.
        aim_a = np.zeros(3) if src == "aod" else a[:3] + view_a[:, 2]*lengths[src]
        aim_b = np.zeros(3) if dst == "aod" else b[:3] + view_b[:, 2]*lengths[dst]
        focus = mix(aim_a, aim_b, v[:, None])
        up = mix(view_a[:, 1], view_b[:, 1], v[:, None])
        forward = unit(focus - eye)
        right = unit(np.cross(up, forward))
        camera = np.stack((right, np.cross(forward, right), forward), -1)
        # Keep the sun moving along the shorter arc even across longitude 0.
        light = reference_light(a, b, u)
        ambient = (1-u if src == "aod" else u if dst == "aod" else np.zeros_like(t))
        parts = basis(eye, camera, globe, light, assets.transforms["Sphere"].m_LocalScale.x)
        # PlanetRing uses aod2lock and lock2land independently. A direct
        # AOD to desktop flight still passes through the lock tint.
        layers = {"aod": 0., "lock": 1., "home": 2.}
        phase = mix(layers[src], layers[dst], u)
        rings = mix(tints[0], tints[1], sat(phase)[:, None])
        rings = mix(rings, tints[2], sat(phase-1)[:, None])
        # PlayEffect moves the group to EffectLoc1/2. StopEffect suppresses
        # the particles over a quarter second on the way back.
        effect = sat((t*seconds - .5)/.5) if dst == "home" else (
            sat(1 - 4*t*seconds) if src == "home" else np.zeros_like(t))
        clip[key] = finish(parts + [np.full_like(t, clip["fov"]), rings, ambient, u, mix(a[18], b[18], u), effect])
    return clip
