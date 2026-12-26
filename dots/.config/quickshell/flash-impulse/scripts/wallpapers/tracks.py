"""Resample the Unity clip's transform bindings, without running Unity scripts."""
from __future__ import annotations

import struct
import zlib

import numpy as np


def sample(clip, times):
    """Evaluate the sparse cubic keys, then append the constant channels."""
    data = clip.m_MuscleClip.m_Clip.data
    stream = data.m_StreamedClip
    if data.m_DenseClip.m_CurveCount:
        raise ValueError("Unsupported dense motion data")
    curves = [[] for _ in range(stream.curveCount)]
    buf = np.asarray(stream.data, dtype="<u4").tobytes()
    offset = 0
    while offset < len(buf):
        t, count = struct.unpack_from("<fi", buf, offset)
        offset += 8
        if not 0 <= count <= len(curves):
            raise ValueError("Bad animation channel count")
        for _ in range(count):
            idx, a, b, c, d = struct.unpack_from("<i4f", buf, offset)
            offset += 20
            if not 0 <= idx < len(curves):
                raise ValueError("Bad animation channel index")
            curves[idx].append((t, a, b, c, d))
    columns = []
    for curve in curves:
        if not curve:
            raise ValueError("Empty animation channel")
        keys = np.array(curve)
        active = np.searchsorted(keys[:, 0], times, side="right") - 1
        t, a, b, c, d = keys[np.maximum(active, 0)].T
        # Unity's first key can be at -FLT_MAX to define the initial value.
        x = np.where(t < -1e10, 0, np.maximum(times - t, 0))
        columns.append(((a * x + b) * x + c) * x + d)
    for value in data.m_ConstantClip.data:
        columns.append(np.full_like(times, value))
    values = np.stack(columns, axis=1)
    if not np.isfinite(values).all():
        raise ValueError("Bad animation value")
    result = {}
    start = 0
    for binding in clip.m_ClipBindingConstant.genericBindings:
        dimension = (4 if binding.attribute == 2 else 3) if binding.typeID == 4 else 1
        result[binding.path, binding.attribute] = values[:, start:start + dimension]
        start += dimension
    if start != len(columns):
        raise ValueError("Unexpected animation bindings")
    return result


def path(name):
    return zlib.crc32(name.encode())


def rotate(angles, v):
    """Unity Euler angles apply local Z, then X, then Y."""
    x, y, z = np.radians(angles.T)
    i, j, k = v
    i, j = i*np.cos(z)-j*np.sin(z), i*np.sin(z)+j*np.cos(z)
    j, k = j*np.cos(x)-k*np.sin(x), j*np.sin(x)+k*np.cos(x)
    return np.array([i*np.cos(y)+k*np.sin(y), j, k*np.cos(y)-i*np.sin(y)])


TRANSITIONS = ("home2lock", "home2aod", "lock2aod", "lock2home", "aod2home", "aod2lock")
STATES = ("aod", "lock", "home")


def timeline(assets, key, output):
    clip = assets.clips[key].read()
    seconds = clip.m_MuscleClip.m_StopTime
    rate = assets.speeds[key]
    if not (0 < seconds <= 10.01 and .25 <= rate <= 4):
        raise ValueError("Unexpected camera timing")
    output["ms"][key] = round(1000 * seconds / rate)
    # Keep every authored frame, including the idle loops. The player
    # interpolates between these samples at the output refresh rate.
    steps = round(seconds * clip.m_SampleRate)
    if not 1 <= steps <= 600:
        raise ValueError("Unexpected animation sample count")
    return sample(clip, np.linspace(0, seconds, steps + 1))


def geometry(assets):
    """Keep the Animator's six directed clips, three loops and material tracks."""
    names = ["PlasticRedSmall", "Glass1", "PlasticRedThin", "PlasticPurple", "Glass2", "PlasticRedBig"]
    extents = [np.ptp(assets.mesh(f"Cylinder_{i}").xyz, 0) / 2 for i in range(1, 7)]
    output = {"format": 2, "kind": "geometry", "ms": {}, "fov": assets.cameras[0]}
    for key in TRANSITIONS + STATES:
        rows = timeline(assets, key, output)
        objects = []
        for i, child in enumerate(names, 1):
            node = f"Cylinder_{i}"
            parent = path(node)
            center = rows[parent, 1]
            euler = rows[parent, 4]
            scale = np.abs(rows[parent, 3])
            half = extents[i - 1] * scale
            rotation = rows.get((path(node + "/" + child), 4), np.zeros_like(center))
            axis = rotate(euler, rotate(rotation, (0, 1, 0))).T
            # A cylinder is symmetric. Keep the same hemisphere across
            # neighbouring samples, including ambiguous 180-degree turns.
            for j in range(1, len(axis)):
                if axis[j] @ axis[j - 1] < 0:
                    axis[j] *= -1
            objects.append(np.column_stack((center, half[:, 0], axis, half[:, 1])))

        def scalar(name):
            return rows.get((0, path(name)), np.zeros((len(center), 1)))

        for lamp in ("Directional Light Day", "Directional Light Night"):
            axis = rotate(rows[path(lamp), 4], (0, 0, -1)).T
            # Unity Light.m_Intensity
            objects.append(np.hstack((axis, rows[path(lamp), 898800009])))
        for name in ("GlassState", "GlassStateNight", "PlasticState", "PlasticStateNight"):
            objects.extend(scalar(name + "." + c) for c in "rgb")
            objects.append(scalar("stateValue") if name != "GlassStateNight"
                           else rows[path("camCenter"), 1][:, 2:3])
        for pane in ("glass1", "glass2"):
            for state in ("AOD", "Lock", "Home"):
                objects.extend(scalar(pane + "TexAnim" + state + "." + c) for c in "xyzw")
        output[key] = np.hstack(objects).round(6).tolist()
    return output


def mountain(assets):
    """Keep world position, view target and all four controller weights."""
    output = {"format": 2, "kind": "snowmountain", "ms": {}, "fov": 19.1}
    if assets.clips:
        output["fov"] = assets.cameras[0]
        for key in TRANSITIONS:
            curves = timeline(assets, key, output)
            rows = [curves[0, 1]]
            for name in ("lookAt.x", "lookAt.y", "lookAt.z", "darkState",
                         "stateValue", "targetheightvalue", "rotValue"):
                rows.append(curves[0, path(name)])
            output[key] = np.hstack(rows).round(6).tolist()
    else:
        # The 2.7 player contains old DSFK clips but CameraCtrl actually
        # approaches the target of each channel by 2.5 * dt every tick.
        # Reproduce the 60 Hz reference on a continuous time base. The
        # reduced-rate tail starts at 1.2 s. Never snap the remaining 5%.
        # Positions are expressed here in the Unity edition's Z convention.
        poses = {
            "aod":  [79.3, -36.95, -180., 2.18, -9.7, .671, 1, 0, 0, 0],
            "lock": [-3.02, -9.44, -64.5, 1.076, -2.55, .67, 0, .5, 1, 0],
            "home": [-31.6, -10.6, -66.8, -.34, -4.12, .67, 0, 1, 1, 1],
        }
        output["follow"] = 2.5
        for key in TRANSITIONS:
            start, end = key.split("2")
            output["ms"][key] = 3600
            output[key] = [poses[start], poses[end]]
    return output
