"""The importer tests need neither Android assets nor a texture decoder."""
from io import BytesIO
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import zipfile

from brand import import_moon


class MoonImport(unittest.TestCase):
    def test_unknown_package_is_rejected_before_extraction(self):
        with tempfile.TemporaryDirectory() as tmp:
            package = Path(tmp, "unrecognized.apk")
            package.write_bytes(b"not a supported package")
            folder = Path(tmp, "moon")
            with self.assertRaisesRegex(ValueError, "Expected the Moon"):
                import_moon.install(package, folder)
            self.assertFalse(folder.exists())

    def test_failed_import_preserves_previous_install(self):
        with tempfile.TemporaryDirectory() as tmp:
            package = Path(tmp, "mock.apk")
            with zipfile.ZipFile(package, "w"):
                pass
            folder = Path(tmp, "moon")
            folder.mkdir()
            (folder / "moon.json").write_text("existing")

            def partial(archive, target):
                (target / "globe.jpg").write_bytes(b"partial")
                raise ValueError("missing chart")

            with patch.object(import_moon, "verify"), patch.object(import_moon, "prepare", partial):
                with self.assertRaisesRegex(ValueError, "missing chart"):
                    import_moon.install(package, folder)
            self.assertEqual([f.name for f in folder.iterdir()], ["moon.json"])
            self.assertEqual((folder / "moon.json").read_text(), "existing")

    def test_verify_rewinds(self):
        stream = BytesIO(b"fixture")
        with patch.object(import_moon, "PACKAGE_SHA256", import_moon.hashlib.sha256(stream.getvalue()).hexdigest()):
            import_moon.verify(stream)
        self.assertEqual(stream.tell(), 0)
