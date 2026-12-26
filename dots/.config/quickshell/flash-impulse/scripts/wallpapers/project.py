"""Project the source triangles once, with a z-buffer and antialiased UVs."""
from __future__ import annotations

import moderngl
import numpy as np
from PIL import Image


class Projector:
    """Offscreen EGL at import time. Quickshell only needs the prepared maps."""

    def __init__(self):
        self.context = moderngl.create_context(standalone=True, backend="egl", require=330)
        self.program = self.context.program(
            vertex_shader="""#version 330
                in vec4 point;
                in vec2 uv;
                out vec2 coords;
                void main() {
                    gl_Position = point;
                    coords = vec2(uv.x, 1. - uv.y);
                }
            """,
            fragment_shader="""#version 330
                in vec2 coords;
                uniform sampler2D paint;
                out vec4 pixel;
                void main() {
                    vec4 c = texture(paint, coords);
                    if (c.a < 0.20) discard;
                    pixel = vec4(c.rgb, 1.0);
                }
            """)
        self.context.enable(moderngl.DEPTH_TEST)

    def close(self):
        self.program.release()
        self.context.release()

    def render(self, mesh, points, surfaces, size):
        """Accept xyz (implicit w=1) or clip-space xyzw. Row zero is the top."""
        ctx = self.context
        data = np.column_stack((points, mesh.uv)).astype("<f4")
        if not np.isfinite(data).all():
            raise ValueError("Invalid mesh coordinates")
        vbo = ctx.buffer(data.tobytes())
        fbo = ctx.simple_framebuffer(size, components=4)
        fbo.use()
        fbo.clear()
        try:
            for index, image in surfaces:
                indices = mesh.faces[index]
                if indices.min() < 0 or indices.max() >= len(data):
                    raise ValueError("Invalid triangle index")
                ibo = ctx.buffer(indices.astype("<u4").tobytes())
                vao = ctx.vertex_array(self.program, [(vbo, f"{points.shape[1]}f 2f", "point", "uv")], ibo)
                texture = ctx.texture(image.size, 4, image.convert("RGBA").tobytes())
                try:
                    texture.repeat_x = texture.repeat_y = False
                    texture.build_mipmaps()
                    texture.use()
                    vao.render()
                finally:
                    texture.release()
                    vao.release()
                    ibo.release()
            rgb = Image.frombytes("RGBA", size, fbo.read(components=4))
            depth = Image.frombytes("L", size, fbo.read(components=1, attachment=-1, dtype="f1"))
            return rgb, depth
        finally:
            vbo.release()
            fbo.release()


def view(xyz, target, azimuth, elevation, width, height):
    """Orthographic view in the source model's local Z-up frame."""
    a, b = np.radians((azimuth, elevation))
    c, s, ce, se = np.cos(a), np.sin(a), np.cos(b), np.sin(b)
    pts = (xyz - target) @ np.array([[c, -s, 0], [se*s, se*c, -ce],
                                     [-ce*s, -ce*c, -se]]).T
    pts[:, 0] *= 2 / width
    pts[:, 1] *= 2 / height
    pts[:, 2] = (pts[:, 2] - pts[:, 2].min()) / max(np.ptp(pts[:, 2]), 1.e-6) * 1.96 - .98
    return pts
