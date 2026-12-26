"""Synthetic Super Wallpaper scenes. No APKs, network or display."""
from contextlib import contextmanager
from io import BytesIO
import math
import runpy
from pathlib import Path
import struct
import sys
import tempfile
from types import SimpleNamespace as Data
import unittest
from zipfile import ZipFile

import numpy as np


@contextmanager
def source():
    directory = Path(__file__).resolve().parents[1] / "dots/.config/quickshell/flash-impulse/scripts/wallpapers"
    sys.path.insert(0, str(directory))
    try:
        yield
    finally:
        sys.path.pop(0)


with source():
    import camera
    import clouds
    import scene_mesh
    import stars
    import tracks


class SceneData(unittest.TestCase):
    def test_shader_cache_keys_follow_compiled_programs(self):
        generator = Path(__file__).resolve().parents[1] / "brand/shader_urls.py"
        urls = runpy.run_path(str(generator))
        self.assertEqual(urls["OUTPUT"].read_text(encoding="utf-8"), urls["source"](),
                         "Regenerate the shader URLs with python3 brand/shader_urls.py")

    def test_sparse_sky_keeps_colour_and_gutters(self):
        # Different stars on all six cube faces, including both sides of
        # a page boundary. Compare every source texel and the mip gutters.
        faces = np.zeros((6, 32, 32, 3), dtype=np.uint8)
        for i, face in enumerate(faces):
            face[0, 0] = [1, 2, 3]
            face[7:9, 15:17] = [i + 1, 127, 255]
        atlas = stars.atlas(faces, 32, 6)
        self.assertEqual(atlas.shape[0] % 4, 0)
        for i, face in enumerate(faces):
            padded = np.pad(face, ((2, 2), (2, 2), (0, 0)), mode="edge")
            for y in range(4):
                for x in range(4):
                    u, v = atlas[y, i*4+x, :2].astype(int) * 12
                    page = padded[y*8:y*8+12, x*8:x*8+12]
                    if not v:
                        self.assertFalse(page.any())
                    else:
                        np.testing.assert_array_equal(atlas[v:v+12, u:u+12], page)
        with self.assertRaises(ValueError):
            stars.atlas(faces, 64, 6)
        with self.assertRaises(ValueError):
            stars.atlas(faces[:5], 32, 6)

    def test_camera_basis(self):
        np.testing.assert_allclose(camera.rotation(0, 90, 0)[:, 2], [1, 0, 0], atol=1e-8)
        t = np.linspace(-180, 180, 35)
        basis = camera.rotation(t, -t, t + 10)
        np.testing.assert_allclose(np.linalg.det(basis), 1., atol=1e-8)
        with self.assertRaises(ValueError):
            camera.states(struct.pack("<I", 6), (4, 6, 2))

    def test_gallery_landing_uses_the_live_camera(self):
        track = dict(kind="mars", fov=60., ground=[0., 0., 1., 0.], land=[0., 0., 4.])
        # Two points at twice the distance retain the same screen position.
        xyz = np.array([[.5, 1., 0.], [1., 2., -4.]])
        a = camera.landing_projection(xyz, track, 1)
        self.assertEqual(a.shape, (2, 4))
        np.testing.assert_allclose(a[:, :2] / a[:, 3:], [[-math.sqrt(3)/4, -math.sqrt(3)/5]]*2)
        self.assertLess(a[0,2] / a[0,3], a[1,2] / a[1,3])
        track["kind"] = "earth"
        # The shipwreck keeps its original horizontal axis in landscape.
        shore = camera.landing_projection(np.array([[.5, 0., 0.], [0., .5, 0.]]), track, 4)
        np.testing.assert_allclose(shore[:, :2] * .90, np.diag([.5, -.8]) * math.sqrt(3))
        ridge = camera.landing_projection(xyz, track, 5)
        np.testing.assert_allclose(ridge[:, :2] * .94, -a[:, :2])

    def test_earth_landmarks_and_camera(self):
        earth = Data(clips={}, textures={"earth_basecolor": True}, transforms={})
        for site in range(1, 6):
            clip = camera.planet(earth, True, site)
            self.assertEqual(clip["ms"]["home2aod"], 2000)
            for key in tracks.TRANSITIONS:
                samples = np.array(clip[key])
                self.assertEqual(samples.shape, (round(clip["ms"][key] * .12) + 1, 24))
                self.assertTrue(np.isfinite(samples).all())
                axes = samples[:, 3:12].reshape(-1,3,3)
                np.testing.assert_allclose(np.linalg.det(axes), 1., atol=2e-6)
            # The second half of the 2.7 departure is an intentional hold.
            self.assertEqual(clip["home2aod"][120], clip["home2aod"][-1])
            self.assertAlmostEqual(clip["lock2home"][-1][18], 1.)
            self.assertAlmostEqual(clip["home2lock"][0][23], clip["home2aod"][0][23])
            self.assertEqual(clip["spin"], 2.)
            rig, _, _ = camera.landscape(earth, True, site)
            self.assertEqual(len(rig), 12)
            self.assertGreater(rig[2], 0)
            self.assertAlmostEqual(np.dot(rig[6:9], rig[9:]), 0., places=7)
            _, basis, _ = camera.landscape(earth, True, site)
            turn = camera.ground_motion(earth, site, basis, True)
            self.assertAlmostEqual(np.linalg.norm(turn[:3]), 1., places=6)
            self.assertEqual(turn[3], 15. if site == 1 else 10.)
        self.assertAlmostEqual(np.linalg.norm(clip["aod2lock"][0][:3]), 6.3, places=6)
        self.assertGreater(clip["aod2lock"][0][23] - clip["aod2lock"][-1][23], 60)

    def test_local_pitch(self):
        data = bytearray(160)
        asset = Data(land_data={3: data})
        for pitch in [30., 12.25]:
            struct.pack_into("<f", data, 116, pitch)
            axis = camera.ground_motion(asset, 3, camera.rotation(0, 90, -90), False)
            np.testing.assert_allclose(axis, [-1., 0., 0., pitch], atol=1e-7)
        struct.pack_into("<f", data, 116, math.nan)
        with self.assertRaisesRegex(ValueError, "rotation"):
            camera.ground_motion(asset, 3, np.eye(3), False)

    def test_an_actor_for_every_saturn_route(self):
        preset = []
        for n in (4, 6, 2):
            preset.append(struct.pack("<I", n))
            for i in range(n):
                preset.append(struct.pack("<24f", -200., 10., i*4, 0., 90., 0., *([0.]*18)))
        node = Data(m_LocalRotation=Data(x=0,y=0,z=0,w=1), m_LocalScale=Data(x=80))
        rig = Data(camera_data=b"".join(preset) + struct.pack("<3f", .75, 1, .3),
                   ring_data=struct.pack("<12f", *([.2]*4+[.5]*4+[1.]*4)),
                   cameras=[45], transforms={"Saturn": node, "Sphere": node})
        locations, locks = set(), set()
        for site in range(1,7):
            clip = camera.saturn(rig, site)
            locations.add(clip["effect"])
            locks.add(clip["lock2home"][0][2])
            self.assertEqual(clip["lock2home"][0][19], .5)
            self.assertEqual(clip["lock2home"][-1][19], 1.)
            self.assertEqual(clip["lock2home"][59][23], 0.)
            self.assertEqual(clip["lock2home"][-1][23], 1.)
        self.assertEqual(locations, {1,2})
        self.assertEqual(len(locks), 6)

    def test_clip_cubic_and_constant(self):
        stream = struct.pack("<fii4f", 0., 1, 0, 1., 2., 3., 4.)
        data = Data(m_DenseClip=Data(m_CurveCount=0), m_StreamedClip=Data(
            curveCount=1, data=np.frombuffer(stream, "<u4")), m_ConstantClip=Data(data=[0., 14.]))
        binding = Data(typeID=4, attribute=1, path=0)
        clip = Data(m_SampleRate=60, m_MuscleClip=Data(m_StopTime=10., m_Clip=Data(data=data)),
                    m_ClipBindingConstant=Data(genericBindings=[binding]))
        assets = Data(clips={"home": Data(read=lambda: clip)}, speeds={"home": 1.25})
        result = {"ms": {}}
        frame = tracks.timeline(assets, "home", result)[0,1]
        self.assertEqual(result["ms"]["home"], 8000)
        self.assertEqual(frame.shape, (601, 3))
        np.testing.assert_allclose(frame[30], [6.125, 0, 14])
        clip.m_SampleRate = 5000
        with self.assertRaises(ValueError):
            tracks.timeline(assets, "home", result)
        data.m_StreamedClip.data = np.frombuffer(struct.pack("<fii4f", 0.,1,-1,1,2,3,4), "<u4")
        with self.assertRaises(ValueError):
            tracks.sample(clip, np.array([0.]))

    def test_mesh_layout_and_bounds(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp)
            scene_mesh.export(path, "tile", np.eye(3), [[0,1,2]])
            blob = (path / "tile.mesh").read_bytes()
            magic, version, count = struct.unpack_from("<3I", blob)
            self.assertEqual((magic, version, count+44), (0xC8A07F4D, 7, len(blob)))
            self.assertEqual(struct.unpack_from("<I", blob, 20)[0], 32)
            self.assertIn(b"attr_uv0", blob)
            self.assertNotIn(b"attr_color", blob)
            for bond in ([[0,1,-1]], [[0,1,3]], []):
                with self.assertRaises(ValueError):
                    scene_mesh.export(path, "bad", np.eye(3), bond)
            with self.assertRaises(ValueError):
                scene_mesh.export(path, "bad", np.eye(3), [[0,1,2]], np.full((3,2), math.nan))
            self.assertFalse((path / "bad.mesh").exists())

    def test_unknown_particle_graph(self):
        with ZipFile(BytesIO(), "w") as z:
            z.writestr(clouds.SCENE, b" " * 1159703)
            with self.assertRaisesRegex(ValueError, "Unrecognised"):
                clouds.filament_scene(z)

    def test_lua_camera_follow(self):
        clip = tracks.mountain(Data(clips={}))
        self.assertEqual(clip["follow"], 2.5)
        for name in tracks.TRANSITIONS:
            self.assertEqual(np.shape(clip[name]), (2, 10))
            opposite = "2".join(reversed(name.split("2")))
            self.assertEqual(clip[name][0], clip[opposite][1])
            self.assertEqual(clip["ms"][name], 3600)
