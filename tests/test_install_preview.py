"""Exercise the documented previews with disposable homes and mocked tools."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]


class InstallPreviewTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.home = Path(temp.name)
        self.repo = self.home / "repo"
        # Local package builds can contain gigabytes of untracked source
        # trees. Only stage the scripts and manifests needed by the preview.
        for group in ("lib", "subcmd-install", "subcmd-update", "dist-arch", "dist-fedora"):
            target = self.repo / "sdata" / group
            target.mkdir(parents=True)
            for path in (ROOT / "sdata" / group).iterdir():
                if path.suffix == ".sh" or path.name in ("outdate-detect-mode", "feddeps.toml"):
                    shutil.copy2(path, target / path.name)
        for script in ("install.sh", "setup"):
            shutil.copy2(ROOT / script, self.repo / script)
        (self.repo / "os-release").write_text("ID=arch\n")
        (self.repo / "dots/.config/hypr").mkdir(parents=True)
        (self.repo / "dots/.local/share").mkdir(parents=True)
        self.config = self.home / ".config/hypr/hyprland.conf"
        self.config.parent.mkdir(parents=True)
        self.config.write_text("keep this config\n")
        self.old = self.config.with_suffix(".conf.old")
        self.old.write_text("previous backup\n")
        bin_dir = self.home / "bin"
        bin_dir.mkdir()
        # Do not inherit the caller's session, services, keyring or distro.
        self.env = {"HOME": str(self.home), "PATH": f"{bin_dir}:/usr/bin:/bin", "TERM": "dumb"}
        for command in ("hyprctl", "sudo", "secret-tool", "git", "pacman", "systemctl", "yay", "rsync"):
            mock = bin_dir / command
            mock.write_text('#!/bin/sh\necho "$0 $*" >> "$HOME/calls"\nexit 1\n')
            mock.chmod(0o700)

    def invoke(self, *args):
        return subprocess.run(args, cwd=self.repo, env=self.env, stdin=subprocess.DEVNULL,
                              capture_output=True, text=True, timeout=15)

    @unittest.skipIf(os.geteuid() == 0, "Installer rejects root")
    def test_preview_preserves_hyprland(self):
        for args in (("./install.sh", "install"), ("./setup", "update")):
            with self.subTest(args=args):
                result = self.invoke(*args, "--dry-run")
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertIn("[dry-run] mv ", result.stdout)
                self.assertEqual(self.config.read_text(), "keep this config\n")
                self.assertEqual(self.old.read_text(), "previous backup\n")
                self.assertFalse((self.home / ".config/flash-impulse").exists())
                for call in (self.home / "calls").read_text().splitlines():
                    self.assertTrue(call.split("/bin/")[-1].startswith(
                        ("pacman -Qs ", "systemctl --version", "git status ")), call)

    @unittest.skipIf(os.geteuid() == 0, "Installer rejects root")
    def test_fedora_preview_has_no_dnf_transaction(self):
        (self.repo / "os-release").write_text("ID=fedora\n")
        for tool, output in (("dnf", "Transaction ID : 1"), ("yq", "[]"), ("jq", "")):
            mock = self.home / "bin" / tool
            mock.write_text(f'#!/bin/sh\necho "$0 $*" >> "$HOME/calls"\necho "{output}"\n')
            mock.chmod(0o700)
        result = self.invoke("./install.sh", "install", "--dry-run")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("dnf install createrepo_c", result.stdout)
        self.assertFalse((self.repo / "sdata/dist-fedora/user_data.yaml").exists())
        self.assertNotIn("/bin/dnf ", (self.home / "calls").read_text())

    def test_reject_unsupported_previews(self):
        for args in (("rollback",), ("secrets", "clear", "gemini")):
            with self.subTest(args=args):
                result = self.invoke("./install.sh", *args, "--dry-run")
                self.assertEqual(result.returncode, 2)
                self.assertFalse((self.home / "calls").exists())
