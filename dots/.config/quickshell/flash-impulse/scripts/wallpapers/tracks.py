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
            curves[idx].append((t, a, b, c, d))
    columns = []
    for curve in curves:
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


def geometry(assets):
    """Extract six directed paths. Each key has two vec4s per cylinder."""
    names = ["PlasticRedSmall", "Glass1", "PlasticRedThin", "PlasticPurple", "Glass2", "PlasticRedBig"]
    extents = [np.ptp(assets.mesh(f"Cylinder_{i}").xyz, 0) / 2 for i in range(1, 7)]
    output = {}
    for start in ("home", "lock", "aod"):
        for end in ("home", "lock", "aod"):
            if start == end:
                continue
            key = start + "2" + end
            clip = assets.clips[key].read()
            rows = sample(clip, np.linspace(0, clip.m_MuscleClip.m_StopTime, 61))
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
                # Symmetric caps: orient adjacent axes consistently across
                # 180-degree jumps in the authored child rotations.
                for j in range(1, len(axis)):
                    if axis[j] @ axis[j - 1] < 0:
                        axis[j] *= -1
                objects.append(np.column_stack((center, half[:, 0], axis, half[:, 1])))
            output[key] = np.hstack(objects).round(5).tolist()
    return output


def filament_curves(data, times):
    """Resample the camera keys in the supported Snow Mountain DSFK clips."""
    if data[:4] != b"DSFK" or struct.unpack_from("<I", data, 38)[0] != 10:
        raise ValueError("Unexpected Snow Mountain motion")
    offset = 42
    names = []
    for _ in range(10):
        size, = struct.unpack_from("<I", data, offset)
        names.append(data[offset + 4:offset + 3 + size].decode("ascii"))
        offset += 4 + size

    # The component table names the ten camera tracks in a different order
    # for each direction. Values are half floats, times use an unsigned
    # exponent with eleven mantissa bits. Tangents are in frames.
    offset = 0x338
    curves = {}
    for name in names:
        n, = struct.unpack_from("<I", data, offset)
        offset += 4
        keys = []
        for _ in range(n):
            tick, mode, value, incoming, outgoing, _pad = struct.unpack_from("<HBeffH", data, offset)
            offset += 15
            t = (1 + tick % 2048 / 2048) * 2.0**(tick // 2048 - 15) if tick else 0
            if mode != 2:
                raise ValueError("Unknown key interpolation")
            keys.append((t, value, incoming, outgoing))
        offset += 1
        if name not in ("POSTION.X", "Dark State"):
            continue
        if len(keys) < 2 or keys[0][0] != 0 or keys[-1][0] != 2:
            raise ValueError("Incomplete mountain trajectory")
        values = np.empty_like(times)
        for left, right in zip(keys, keys[1:]):
            a, x, _, slope = left
            b, y, end, _ = right
            region = (a <= times) & (times <= b)
            u = (times[region] - a) / (b - a)
            values[region] = x + (y - x) * (3 - 2*u)*u*u + (b - a)*30*u*(1-u)*(
                slope*(1-u) - end*u)
        curves[name] = values
    return curves


def mountain(assets):
    """Two independent weights for the mountain flight and fading sky."""
    output = {}
    for key in ("home2lock", "home2aod", "lock2aod", "lock2home", "aod2home", "aod2lock"):
        times = np.linspace(0, 2, 61)
        if assets.clips:
            curves = sample(assets.clips[key].read(), times)
            pan = curves[0, 1][:, 0]
            shade = curves[0, 1181962330][:, 0]
        else:
            data = assets.archive.read(f"assets/SnowMountain/assets/anim/{key}.ani")
            curves = filament_curves(data, times)
            pan = curves["POSTION.X"]  # spelling in the clip
            shade = curves["Dark State"]
        # Normalise the original horizontal camera travel to our wider lens.
        # Black starts earlier on entry to AOD than when returning from it.
        u = (pan - pan[0]) / (pan[-1] - pan[0])
        if "aod" in key and shade[0] != shade[-1]:
            shade = (shade - shade[0]) / (shade[-1] - shade[0])
        elif key.endswith("aod"):
            # Some Filament clips switch to black immediately. Let the
            # horizon fade as it recedes to avoid a flash on the desktop.
            shade = 1 - (1 - u)**3
        else:
            shade = u
        rows = np.column_stack((u, shade))
        if not np.isfinite(rows).all():
            raise ValueError("Invalid camera values")
        output[key] = rows.clip(0, 1).round(5).tolist()
    return output
