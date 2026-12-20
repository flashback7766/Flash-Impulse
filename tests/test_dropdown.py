"""Exercise the real toggle without connecting to Hyprland or launching Kitty."""
import fcntl
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

TOGGLE = Path(__file__).resolve().parents[1] / "dots/.config/hypr/hyprland/scripts/toggle_dropdown_terminal.sh"


class Dropdown(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.stub("hyprctl", """
case "$1" in
    clients)
        if test -f ready; then
            echo '[{"class":"dropdown-terminal","workspace":{"name":"special:dropdown"},"address":"0xaaa"}]'
        else echo '[]'; fi ;;
    monitors) printf '[{"focused":true,"specialWorkspace":{"name":"%s"}}]' "$VISIBLE" ;;
    dispatch) echo "$2" ;;
esac
""")
        self.stub("setsid", 'touch launched; if test "$FAIL" != yes; then touch ready; fi')

    def stub(self, name, script):
        path = self.root / name
        path.write_text("#!/bin/sh\n" + script + "\n")
        path.chmod(0o755)

    def toggle(self, visible="", fail=""):
        env = dict(os.environ, XDG_RUNTIME_DIR=str(self.root), VISIBLE=visible,
                   FAIL=fail, PATH=f"{self.root}:{os.environ['PATH']}")
        return subprocess.run(["bash", TOGGLE], cwd=self.root, env=env,
                              capture_output=True, text=True, timeout=8)

    def test_open_then_hide(self):
        (self.root / "ready").touch()
        first = self.toggle()
        self.assertEqual(first.returncode, 0, first.stderr)
        self.assertIn("toggle_special", first.stdout)
        self.assertIn("address:0xaaa", first.stdout)
        second = self.toggle("special:dropdown")
        self.assertEqual(second.stdout, 'hl.dsp.workspace.toggle_special("dropdown")\n')
        self.assertFalse((self.root / "launched").exists())

    def test_auto_shown_on_spawn(self):
        result = self.toggle("special:dropdown")
        self.assertIn("address:0xaaa", result.stdout)
        self.assertNotIn("toggle_special", result.stdout)

    def test_parallel_keypress(self):
        with (self.root / "flash-impulse-dropdown.lock").open("w") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            self.assertEqual(self.toggle().stdout, "")
            self.assertFalse((self.root / "launched").exists())

    def test_failed_launch_does_not_open_empty_workspace(self):
        self.stub("sleep", "exit 0")
        result = self.toggle(fail="yes")
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(result.stdout, "")
