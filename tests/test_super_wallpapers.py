"""Local, synthetic inputs only. No Android files or GL dependencies in CI."""
from contextlib import redirect_stderr, redirect_stdout
import hashlib
import io
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import warnings
from zipfile import ZipFile

from brand import import_wallpaper as importer
from brand import import_moon


def bundle(entries):
    buf = io.BytesIO()
    with ZipFile(buf, "w") as archive:
        for name, value in entries:
            archive.writestr(name, value)
    return buf.getvalue()


class Packages(unittest.TestCase):
    asset = ("assets/bin/Data/data.unity3d", b"fixture")
    nested = "system/priv-app/SuperWallpaperSaturn/SuperWallpaperSaturn.apk"

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.package = Path(tmp.name, "spaces + unicode Луна.apk")
        self.root = Path(tmp.name, "wallpapers")
        self.entry = dict(family="geometry", key="geometry-123456789abc", builds=["Fixture 1"], count=2)

    def test_catalog_matches_both_importers(self):
        builds = {}
        families = set()
        keys = set()
        for digest, pack in importer.CATALOG.items():
            family = pack["family"]
            self.assertRegex(digest, "^[a-f0-9]{64}$")
            self.assertNotIn(digest[:12], keys)
            keys.add(digest[:12])
            families.add(family)
            self.assertIn(pack["layout"], ["unity", "filament"])
            for sha, label in pack["builds"].items():
                self.assertRegex(sha, "^[a-f0-9]{64}$")
                self.assertNotIn(sha, builds)
                self.assertRegex(label, "^(Xiaomi|Ouxyl) [0-9.]+$")
                builds[sha] = family
        self.assertEqual(families, set(importer.COUNTS))
        self.assertEqual({k for k, v in builds.items() if v == "moon"},
                         {import_moon.PACKAGE_SHA256, *import_moon.OTHER_RELEASES})

    def test_repack_identifies_assets_without_claiming_a_release(self):
        raw = bundle([self.asset])
        with ZipFile(io.BytesIO(raw)) as archive:
            digest, files = importer.fingerprint(archive)
        sha = hashlib.sha256(raw).hexdigest()
        catalog = {digest: dict(family="mars", layout="unity", builds={sha: "Xiaomi 1"})}
        repack = bundle([("classes.dex", b"ignored"), self.asset, ("../not-extracted", b"example")])
        for content in (raw, repack):
            with patch.object(importer, "CATALOG", catalog), ZipFile(io.BytesIO(content)) as archive:
                pack, names, layout = importer.identify(archive, hashlib.sha256(content).hexdigest())
                self.assertEqual(names, files)
                self.assertEqual(layout, "unity")
                self.assertEqual(pack["key"], "mars-" + digest[:12])
                if content == raw:
                    self.assertEqual(pack["builds"], ["Xiaomi 1"])
                else:
                    self.assertTrue(pack["builds"][0].startswith("Compatible "))

    def test_zip_skips_overlay_and_rejects_ambiguous_ports(self):
        raw = bundle([self.asset])
        entries = [("customize.sh", b"unused"), ("system/overlay/overlay.apk", b"ignored"),
                   (self.nested, raw)]
        self.package.write_bytes(bundle(entries))
        self.assertEqual(importer.read_package(self.package), raw)
        entries.append((self.nested.replace("Saturn", "Earth"), raw))
        self.package.write_bytes(bundle(entries))
        with self.assertRaisesRegex(ValueError, "one unencrypted"):
            importer.read_package(self.package)

    def test_unknown_and_duplicate_assets_never_reach_decoder(self):
        for entries in ([self.asset], [self.asset, self.asset], [("classes.dex", b"")]):
            with warnings.catch_warnings():
                warnings.simplefilter("ignore", UserWarning)
                self.package.write_bytes(bundle(entries))
            with patch.object(importer, "prepare") as prepare, self.assertRaises(ValueError):
                importer.process(self.package, self.root)
            prepare.assert_not_called()
            self.assertFalse(self.root.exists())

    def test_size_bound_before_decode(self):
        self.package.write_bytes(bundle([self.asset]))
        with patch.object(importer, "MAX_SIZE", 3), self.assertRaises(ValueError):
            importer.read_package(self.package)

    def test_bad_package_does_not_skip_or_renumber_the_next_file(self):
        def run(path, *args):
            if path.name == "bad.apk":
                raise ValueError("unrecognized")

        out, err = io.StringIO(), io.StringIO()
        with patch("sys.argv", ["import_wallpaper.py", "bad.apk", "good.apk"]), \
                patch.object(importer, "process", side_effect=run) as process, \
                patch.object(importer.os, "umask"), patch.dict(importer.os.environ), \
                redirect_stdout(out), redirect_stderr(err):
            self.assertEqual(importer.main(), 1)
        self.assertEqual(process.call_count, 2)
        self.assertIn("Package 2/2", out.getvalue())
        self.assertIn("Import failed · bad.apk: unrecognized", err.getvalue())

    @staticmethod
    def prepare(folder):
        for filename in importer.expected("geometry"):
            (folder / filename).write_bytes(b"complete")

    def test_install_coalesces_builds_and_repairs_missing_previews(self):
        importer.install(self.root, self.entry.copy(), self.prepare)
        second = dict(self.entry, builds=["Fixture 2"])
        importer.install(self.root, second, lambda folder: self.fail("duplicate work"))
        packs = importer.library(self.root)["packs"]
        self.assertEqual(len(packs), 1)
        self.assertCountEqual(packs[0]["builds"], ["Fixture 1", "Fixture 2"])
        poster = self.root / self.entry["key"] / "preview-2-light.jpg"
        poster.unlink()
        importer.install(self.root, self.entry.copy(), self.prepare)
        self.assertEqual(poster.read_bytes(), b"complete")

    def test_incomplete_generation_keeps_previous_library(self):
        importer.install(self.root, self.entry.copy(), self.prepare)
        index = self.root / "library.json"
        old = json.loads(index.read_text())
        with self.assertRaisesRegex(ValueError, "Incomplete"):
            importer.install(self.root, dict(self.entry, builds=["Aborted"]),
                             lambda folder: (folder / "motion.json").write_text("partial"), force=True)
        self.assertEqual(importer.library(self.root), old)
        self.assertEqual((self.root / self.entry["key"] / "motion.json").read_bytes(), b"complete")

    def test_future_library_survives_downgrade(self):
        self.root.mkdir()
        file = self.root / "library.json"
        file.write_text('{"version": 99, "packs": []}')
        with self.assertRaisesRegex(ValueError, "Unsupported library"):
            importer.install(self.root, self.entry, self.prepare)
        self.assertEqual(json.loads(file.read_text())["version"], 99)
