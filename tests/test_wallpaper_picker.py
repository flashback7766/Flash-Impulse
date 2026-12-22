"""Exercise the real chooser path without starting a desktop or changing a theme."""
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest


SCRIPT = Path(__file__).resolve().parents[1] / "dots/.config/quickshell/flash-impulse/scripts/colors/switchwall.sh"


class WallpaperPicker(unittest.TestCase):
    def test_cancel_with_saved_accent(self):
        with tempfile.TemporaryDirectory() as temp:
            home = Path(temp)
            config = home / "flash-impulse/config.json"
            config.parent.mkdir()
            initial = json.dumps({"appearance": {"palette": {"accentColor": "#4d5d6d"}}})
            config.write_text(initial)
            for name, program in {
                "xdg-user-dir": 'echo "$HOME"',
                "kdialog": 'echo "$@" > "$HOME/picker"; exit 1',
            }.items():
                path = home / name
                path.write_text("#!/bin/sh\n" + program + "\n")
                path.chmod(0o700)
            # Stub the final operation even if a future regression skips the
            # picker and tries to reapply the theme on cancellation.
            shell = SCRIPT.read_text().removesuffix('main "$@"\n')
            shell += '\nswitch() { exit 99; }\nmain "$@"\n'
            subprocess.run(["bash", "-c", shell, str(SCRIPT)], cwd=home, check=True,
                           env={"PATH": temp + os.pathsep + os.defpath, "HOME": temp,
                                "XDG_CONFIG_HOME": temp}, timeout=5)
            self.assertEqual((home / "picker").read_text().strip(), "--getopenfilename . --title Choose wallpaper")
            self.assertEqual(config.read_text(), initial)
