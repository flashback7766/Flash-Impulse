"""Render gallery tiles with the same shader and framing as the desktop."""
import base64
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

from PIL import Image


SHADERS = Path(__file__).resolve().parents[2] / "modules/ii/background"


def model_poster(folder, track, site, dark):
    """Offscreen Quick 3D uses GLX. Keep the EGL path for headless imports."""
    qml = shutil.which("qml6") or shutil.which("qml", path="/usr/lib/qt6/bin")
    if not qml or not os.getenv("DISPLAY"):
        return None
    meta = {k: track[k] for k in ("kind", "fov", "land", "ground", "follow", "clouds") if k in track}
    job = dict(base=folder.resolve().as_uri() + "/", site=site, dark=dark,
               motion=meta, keys=track["home2lock"][0], ground=1 - (1 - .75 / 60) ** 270)
    args = base64.b64encode(json.dumps(job, separators=(",", ":")).encode()).decode()
    env = dict(os.environ, QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="rhi", QSG_RENDER_LOOP="basic",
               QSG_RHI_BACKEND="opengl", QT_SCALE_FACTOR="1")
    try:
        with tempfile.TemporaryDirectory(dir=folder) as work:
            result = subprocess.run([qml, str(Path(__file__).with_name("Thumbnail.qml")), "--", args],
                                    cwd=work, env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                                    timeout=9, check=False)
            if result.returncode:
                return None
            with Image.open(Path(work) / "tile.png") as im:
                rgb = im.convert("RGB")
                # Some offscreen QPA plugins only support software 2D.
                if any(hi - lo > 8 for lo, hi in rgb.getextrema()):
                    return rgb
    except (OSError, subprocess.TimeoutExpired):
        return None
    return None


def poster(ctx, folder, shader, maps, site, dark, *, earth=False, frame=None, pose=None, stage=0., ambient=0.,
           size=(1024, 640), sky=None):
    code = (SHADERS / (shader + ".frag")).read_text()
    code = code[code.index('#include "super.glsl"'):].replace(
        '#include "super.glsl"', (SHADERS / "super.glsl").read_text())
    if shader in ("planet", "saturn"):
        code = "#define CAMERA\n" + code
    if shader == "planet":
        code = "#define LAND\n" + code
    if shader == "saturn":
        code = "#define RINGS\n" + code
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
    if sky:
        uniforms["skyMotion"] = (sky["sky"][0], 1, 0, sky["starSize"])
        for i, axis in enumerate("XYZ"):
            uniforms["sky" + axis] = tuple(sky["sphere"][3*i:3*i+3])
    if pose:
        for i in range(6):
            uniforms["view" + str(i)] = tuple(pose[i*4:i*4+4])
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
