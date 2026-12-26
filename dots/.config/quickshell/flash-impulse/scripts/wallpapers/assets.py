"""Read only the files covered by the wallpaper catalog's asset digest."""
from __future__ import annotations

from dataclasses import dataclass
from pathlib import PurePosixPath
import re
import struct

import numpy as np
from PIL import Image


@dataclass
class Mesh:
    xyz: np.ndarray
    uv: np.ndarray
    faces: list[np.ndarray]


def ktx(data):
    import texture2ddecoder

    fields = struct.unpack_from("<13I", data, 12)
    w, h = fields[6:8]
    fmt = fields[4]
    block = {0: 4, 4: 6, 7: 8, 11: 10, 13: 12}.get(fmt & 15)
    if (data[:12] != b"\xabKTX 11\xbb\r\n\x1a\n" or fields[0] != 0x04030201
            or fmt & ~15 not in (0x93b0, 0x93d0) or not block
            or not 0 < w <= 8192 or not 0 < h <= 4096):
        raise ValueError("Unknown KTX format")
    offset = 64 + fields[12]
    count, = struct.unpack_from("<I", data, offset)
    payload = data[offset + 4:offset + 4 + count]
    if len(payload) != ((w + block - 1) // block) * ((h + block - 1) // block) * 16:
        raise ValueError("Incomplete KTX texture")
    pixels = texture2ddecoder.decode_astc(payload, w, h, block, block)
    return Image.frombytes("RGBA", (w, h), pixels, "raw", "BGRA")


def land_mesh(data):
    parts, = struct.unpack_from("<I", data, 12)
    layout = struct.unpack_from("<16I", data, 40)
    count, size, short, indices, index_size = layout[11:]
    if data[:8] != b"FILAMESH" or layout[0] != 2 or size != count * 24 or not short:
        raise ValueError("Unexpected Earth surface")
    xyz = np.frombuffer(data, "<f2", count * 4, 104).reshape(-1, 4)[:, :3].astype("f4")
    uv = np.frombuffer(data, "<i2", count * 2, 104 + layout[7]).reshape(-1, 2) / 32767.0
    faces = np.frombuffer(data, "<u2", indices, 104 + size)
    groups = []
    for i in range(parts):
        offset, n = struct.unpack_from("<II", data, 104 + size + index_size + 44 * i)
        groups.append(faces[offset:offset + n].reshape(-1, 3))
    xyz[:, 0] *= -1  # Same local east as the Unity edition.
    return Mesh(xyz, uv, groups)


def mountain_mesh(data):
    """SnowMountain uses a second FILAMESH header and meshoptimizer streams."""
    import meshopt

    vertices, size, short, indices, index_size = struct.unpack_from("<5I", data, 128)
    if data[:16] != b"FILAMESH" * 2 or (vertices, short, indices) != (16301, 1, 95754):
        raise ValueError("Unknown Snow Mountain surface")
    # The total vertex size includes the nine stream lengths.
    xyz_end, = struct.unpack_from("<I", data, 64)
    uv_start, = struct.unpack_from("<I", data, 88)
    vertex = data[188:152 + size]
    xyz = meshopt.decode_vertex_buffer(vertex[:xyz_end], vertices, 12).view("<f4").reshape(-1, 3)
    uv = meshopt.decode_vertex_buffer(vertex[uv_start:], vertices, 8).view("<f4").reshape(-1, 2)
    buf = data[152 + size:152 + size + index_size]
    faces = meshopt.decode_index_buffer(buf, indices, 4).view("<u4").reshape(-1, 3)
    return Mesh(xyz * [-100, 100, 100], uv, [faces[:6776], faces[6776:]])


class Assets:
    """Index textures and meshes once. Decode individual images on demand."""

    def __init__(self, archive, names, layout):
        self.archive = archive
        self.textures = {}
        self.meshes = {}
        self.clips = {}
        self.speeds = {}
        self.cameras = []
        self.transforms = {}
        self.camera_data = None
        self.planet_speed = None
        self.ring_data = None
        self.land_data = {}
        if layout == "unity":
            self._unity(names)
            return
        for name in names:
            if name.endswith(".ktx"):
                key = PurePosixPath(name).stem.split("_astc")[0]
                self.textures[key] = name
            elif name.endswith("/center.001.fmesh"):
                self.meshes["center.001"] = mountain_mesh(archive.read(name))
            elif re.search(r"/land\d\.filamesh$", name):
                self.meshes[PurePosixPath(name).stem] = land_mesh(archive.read(name))

    def _unity(self, names):
        import UnityPy

        # Older Android builds split sharedassets into numbered 1 MiB
        # chunks. Resource assets next to them have GUIDs for file names.
        parts = [name for name in names if ".split" in name]
        groups = [[name] for name in names if name not in parts]
        if parts:
            groups.append(sorted(parts, key=lambda n: int(n.rsplit(".split", 1)[1])))
        for group in groups:
            data = b"".join(self.archive.read(name) for name in group)
            env = UnityPy.load(data)
            for obj in env.objects:
                kind = obj.type.name
                if kind == "AnimatorController":
                    controller = obj.read()
                    names_by_id = dict(controller.m_TOS)
                    for machine in controller.m_Controller.m_StateMachineArray:
                        for state in machine.data.m_StateConstantArray:
                            self.speeds[names_by_id[state.data.m_NameID]] = state.data.m_Speed
                elif kind == "Camera":
                    self.cameras.append(obj.read().field_of_view)
                elif kind == "Transform":
                    node = obj.read()
                    name = node.m_GameObject.deref().peek_name()
                    if name == "Caver2" and node.m_Father.m_PathID:
                        # These five quads share a name, but have different
                        # translations, scales and parents in each Unity scene.
                        parent = node.m_Father.deref().read().m_GameObject.deref().peek_name()
                        name = parent + "/" + name
                    self.transforms[name] = node
                elif kind == "MonoBehaviour" and obj.byte_size in (432, 440, 1496, 192, 52, 96):
                    # Only serialised controller parameters on the verified
                    # scene objects. No Android code or plugin is loaded.
                    actor = obj.read(check_read=False).m_GameObject
                    if not actor.m_PathID:
                        continue
                    label = actor.deref().peek_name() or ""
                    if label == "Main Camera" and obj.byte_size in (432, 440, 1496):
                        self.camera_data = obj.get_raw_data()[32:]
                    elif label == "Sphere" and obj.byte_size == 52:
                        self.planet_speed = struct.unpack_from("<f", obj.get_raw_data(), 32)[0]
                    elif label == "Rings" and obj.byte_size == 96:
                        self.ring_data = obj.get_raw_data()[32:]
                    elif re.fullmatch("(?:mars|earth)[1-5]", label) and obj.byte_size == 192:
                        self.land_data[int(label[-1])] = obj.get_raw_data()[32:]
                if kind in ("Texture2D", "Mesh", "AnimationClip"):
                    key = obj.peek_name()
                    if kind == "Texture2D":
                        self.textures[key] = obj
                    elif kind == "Mesh":
                        # Mars has two identically named landing meshes. Their
                        # local bounding boxes differ even when IDs change.
                        if key == "land_scape1" and obj.read().m_LocalAABB.m_Center.y > .93:
                            key = "land_scape2"
                        self.meshes[key] = obj
                    else:
                        self.clips[key] = obj

    def image(self, key):
        value = self.textures[key]
        return ktx(self.archive.read(value)) if isinstance(value, str) else value.read().image

    def mesh(self, key):
        value = self.meshes[key]
        if isinstance(value, Mesh):
            return value
        from UnityPy.helpers.MeshHelper import MeshHandler

        mesh = MeshHandler(value.read())
        mesh.process()
        return Mesh(np.asarray(mesh.m_Vertices), np.asarray(mesh.m_UV0),
                    [np.asarray(part) for part in mesh.get_triangles()])
