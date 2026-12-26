"""Render gallery tiles with the same shader and framing as the desktop."""
from pathlib import Path

from PIL import Image


SHADERS = Path(__file__).resolve().parents[2] / "modules/ii/background"


def poster(ctx, folder, shader, maps, site, dark, *, earth=False, frame=None, stage=0., ambient=0.,
           size=(640, 400)):
    code = (SHADERS / (shader + ".frag")).read_text()
    code = code[code.index('#include "super.glsl"'):].replace(
        '#include "super.glsl"', (SHADERS / "super.glsl").read_text())
    program = ctx.program(vertex_shader="""#version 330
        out vec2 qt_TexCoord0;
        void main() {
            qt_TexCoord0 = vec2((gl_VertexID<<1)&2, gl_VertexID&2);
            gl_Position = vec4(qt_TexCoord0 * 2. - 1., 0., 1.);
        }""", fragment_shader="#version 330\n#define POSTER\n" + (
            "#define GLASS\n" if frame else "") + code)
    uniforms = dict(viewport=size, stage=stage, ambient=ambient, wave=1., night=float(dark),
                    variant=float(site), accent=ambient if shader == "mountain" else float(earth), zoom=1.07)
    if frame:
        for i in range(6):
            uniforms["body" + str(i+1)] = tuple(frame[i*8:i*8+4])
            uniforms["axis" + str(i+1)] = tuple(frame[i*8+4:i*8+8])
    for name, value in uniforms.items():
        if name in program:
            program[name].value = value
    vao = ctx.vertex_array(program, [])
    framebuffer = ctx.simple_framebuffer(size)
    textures = []
    try:
        framebuffer.use()
        for i, name in enumerate(maps):
            with Image.open(folder / name) as im:
                im.draft("RGB", (768, 480))
                tex = ctx.texture(im.size, 4, im.convert("RGBA").tobytes())
            textures.append(tex)
            tex.repeat_x = tex.repeat_y = False
            tex.build_mipmaps()
            tex.use(i)
            program["map" + str(i + 1)].value = i
        framebuffer.clear()
        vao.render(vertices=3)
        return Image.frombytes("RGB", size, framebuffer.read())
    finally:
        for tex in textures:
            tex.release()
        framebuffer.release()
        vao.release()
        program.release()
