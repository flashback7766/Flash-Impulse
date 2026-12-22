"""Power-key ownership is scoped to one Hyprland instance, never the lid."""
import fcntl
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

GUARD = Path(__file__).resolve().parents[1] / "dots/.config/hypr/hyprland/scripts/power-key.sh"


class PowerKey(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.base = Path(work.name)
        self.session = self.base / "hypr" / "test"
        self.session.mkdir(parents=True)
        (self.session / "hyprland.lock").write_text("12345\nwayland-7\n")
        for name in ("systemd-inhibit", "notify-send"):
            mock = self.base / name
            mock.write_text('#!/bin/sh\nprintf "%s\\n" "$@" > "${0##*/}.args"\nexit "${STATUS:-0}"\n')
            mock.chmod(0o700)

    def guard(self, status=0):
        env = dict(os.environ, PATH=f"{self.base}:{os.environ['PATH']}",
                   XDG_RUNTIME_DIR=str(self.base), HYPRLAND_INSTANCE_SIGNATURE="test",
                   STATUS=str(status))
        return subprocess.run(["bash", GUARD], cwd=self.base, env=env, timeout=3).returncode

    def test_only_power_until_compositor_exit(self):
        self.assertEqual(self.guard(), 0)
        args = (self.base / "systemd-inhibit.args").read_text().splitlines()
        self.assertEqual([s for s in args if s.startswith("--what")], ["--what=handle-power-key"])
        self.assertIn("--mode=block", args)
        self.assertEqual(args[-2:], ["waitpid", "12345"])
        self.assertFalse((self.base / "notify-send.args").exists())

    def test_duplicate_start(self):
        with (self.session / "flash-power-key.lock").open("w") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            self.assertEqual(self.guard(), 0)
        self.assertFalse((self.base / "systemd-inhibit.args").exists())

    def test_failed_claim_warns_about_poweroff(self):
        self.assertNotEqual(self.guard(1), 0)
        self.assertIn("Super+Alt+L", (self.base / "notify-send.args").read_text())

    def test_invalid_pid_cannot_outlive_session(self):
        (self.session / "hyprland.lock").write_text("wayland-1\n")
        self.assertNotEqual(self.guard(), 0)
        self.assertFalse((self.base / "systemd-inhibit.args").exists())
