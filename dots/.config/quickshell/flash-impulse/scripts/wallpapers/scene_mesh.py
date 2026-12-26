"""Local Qt Quick 3D meshes from the verified scene vertex buffers."""
from __future__ import annotations

from struct import pack

import numpy as np


def aligned(data):
    # Qt's mesh writer advances to the *next* 32-bit word even if aligned.
    return data + bytes(4 - len(data) % 4)


def export(folder, name, xyz, faces, uv=None):
    """One subset, triangle indices and interleaved position, normal and UV."""
    xyz = np.asarray(xyz, dtype=float)
    faces = np.asarray(faces, dtype=int)
    if (xyz.ndim != 2 or xyz.shape[1] != 3 or not np.isfinite(xyz).all()
            or faces.ndim != 2 or faces.shape[1] != 3 or not faces.size
            or faces.min() < 0 or faces.max() >= len(xyz)):
        raise ValueError("Invalid scene vertices")
    if uv is None:
        uv = np.zeros((len(xyz), 2))
    if uv.shape != (len(xyz), 2) or not np.isfinite(uv).all():
        raise ValueError("Invalid texture coordinates")

    a, b, c = xyz[faces].transpose(1, 0, 2)
    normals = np.zeros_like(xyz)
    cross = np.cross(b - a, c - a)
    for i in range(3):
        np.add.at(normals, faces[:, i], cross)
    normals /= np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-12)

    write(folder, name, faces, [(b"attr_pos", xyz), (b"attr_norm", normals), (b"attr_uv0", uv)])


def write(folder, name, faces, channels, padding=0.):
    xyz = channels[0][1]
    attributes, stride = [], 0
    for key, channel in channels:
        if (channel.ndim != 2 or len(channel) != len(xyz) or len(xyz) > 65535
                or not np.isfinite(channel).all() or not 1 <= channel.shape[1] <= 4):
            raise ValueError("Invalid scene vertex channel")
        attributes.append((key, channel.shape[1], stride))
        stride += 4 * channel.shape[1]
    vertices = np.hstack([data for _, data in channels]).astype("<f4").tobytes()
    indices = faces.astype("<u2").tobytes()
    # Qt Quick 3D mesh v7. No skeletons, LOD data or morph targets.
    body = pack("<14I", 0, len(attributes), stride, 0, len(vertices), 3, 0, len(indices), 0, 1, 0, 0, 7, 2)
    body += aligned(b"".join(pack("<4I", 0, 10, n, offset) for _, n, offset in attributes))
    for key, _, _ in attributes:
        body += pack("<I", len(key) + 1) + aligned(key + b"\0")
    body += aligned(vertices) + aligned(indices)
    body += aligned(pack("<2I6f5I", faces.size, 0, *(xyz.min(0)-padding), *(xyz.max(0)+padding), 0, 2, 0, 0, 0))
    body += aligned("A\0".encode("utf-16le")) + bytes(8)
    data = pack("<3I", 0xC8A07F4D, 7, len(body)) + body
    directory = pack("<Q6I", 0, 1, 0, 0x21207DD9, 1, len(data), 1)
    (folder / (name + ".mesh")).write_bytes(data + directory)


def cylinders(assets, folder):
    for i in range(1, 7):
        mesh = assets.mesh(f"Cylinder_{i}")
        # Scale to unit radius and unit half-height, preserving the different
        # rounded profiles. Z points towards the viewer in Qt.
        xyz = mesh.xyz / (np.ptp(mesh.xyz, 0) * .5) * [1, 1, -1]
        export(folder, f"disc-{i}", xyz, mesh.faces[0][:, ::-1], mesh.uv)


def summit(mesh, folder):
    # The mountain is modelled Z up. The two APK pipelines wind triangles
    # in opposite directions and split the detailed peak from the foothills.
    xyz = mesh.xyz[:, [0, 2, 1]] * [-1, 1, -1]
    for index, faces in enumerate(mesh.faces):
        export(folder, f"ridge-{index}", xyz, faces, mesh.uv)



def debris(assets, folder):
    """Batch the two EffectLoc hierarchies into sphere-space draw calls."""
    from camera import node_rotation

    def transform(node):
        p, s = node.m_LocalPosition, node.m_LocalScale
        m = np.eye(4)
        m[:3, :3] = node_rotation(node) * [s.x, s.y, s.z]
        m[:3, 3] = [p.x, p.y, p.z]
        return m

    stone = assets.mesh("sphere1")
    base = transform(assets.transforms["Sphere"])
    for i in (1, 2):
        effect = np.linalg.inv(base) @ transform(assets.transforms[f"EffectLoc{i}"])
        pts, indices, uv, sprites = [], [], [], []
        rng = np.random.default_rng(i)

        def add(node, parent):
            model = parent @ transform(node)
            if node.m_Children:
                for child in node.m_Children:
                    add(child.deref().read(), model)
            elif node.m_GameObject.deref().peek_name().startswith("Quad"):
                # RandomPos.Reset offsets within a five-unit sphere, then
                # decelerates along the forward vector of the chosen group.
                offset = rng.normal(size=3)
                offset *= 5 * rng.random() ** (1/3) / np.linalg.norm(offset)
                center = model[:3, 3] + parent[:3, :3] @ offset
                size = np.linalg.norm(model[:3, 0])
                sprites.append((center, effect[:3, 2], [size, rng.uniform(.2, .3)]))
            else:
                indices.append(stone.faces[0] + len(pts)*len(stone.xyz))
                pts.append(stone.xyz @ model[:3, :3].T + model[:3, 3])
                uv.append(stone.uv)

        for name in ("StonesHuge", "StonesBig", "StonesPart"):
            add(assets.transforms[name], effect)
        export(folder, f"rock-{i}", np.vstack(pts), np.vstack(indices), np.vstack(uv))
        corners = np.tile([[-.5,-.5], [.5,-.5], [.5,.5], [-.5,.5]], (len(sprites), 1))
        center, axis, size = [np.repeat(v, 4, axis=0) for v in zip(*sprites)]
        faces = (np.arange(len(sprites))[:, None]*4 + [0,1,2, 0,2,3]).reshape(-1, 3)
        write(folder, f"dust-{i}", faces, [(b"attr_pos", center), (b"attr_norm", axis),
              (b"attr_uv0", corners), (b"attr_uv1", size)], padding=.5)
