"""No display server or running desktop required."""
import importlib.util
import tempfile
from pathlib import Path
from unittest import TestCase, mock

ROOT = Path(__file__).resolve().parents[1] / "dots/.config"
TOOL = ROOT / "quickshell/flash-impulse/scripts/desktop/desktop.py"
spec = importlib.util.spec_from_file_location("desktop", TOOL)
desktop = importlib.util.module_from_spec(spec)
spec.loader.exec_module(desktop)


def monitor(name, x, serial=""):
    return dict(name=name, make="Vendor", model="Panel", serial=serial, width=1920,
                height=1080, x=x, y=0, transform=0, refreshRate=60, scale=1)


class DisplayTests(TestCase):
    def setUp(self):
        self.laptop = monitor("eDP-1", 0)
        self.external = monitor("DP-2", 1920, "123")
        self.screens = [self.laptop, self.external]

    def test_identity_ignores_order_and_position(self):
        key = desktop.identity(self.screens)
        self.external["x"] = -1920
        self.assertEqual(key, desktop.identity(self.screens[::-1]))
        self.external["serial"] = "456"
        self.assertNotEqual(key, desktop.identity(self.screens))

    def test_disabled_primary(self):
        self.laptop["disabled"] = True
        with self.assertRaises(ValueError):
            desktop.validate(desktop.snapshot(self.screens), self.screens, "eDP-1")

    def test_overlap_except_mirror(self):
        self.external["x"] = 0
        with self.assertRaises(ValueError):
            desktop.validate(desktop.snapshot(self.screens), self.screens, "")
        self.external["mirrorOf"] = "eDP-1"
        desktop.validate(desktop.snapshot(self.screens), self.screens, "")

    def test_rotated_scaled(self):
        self.laptop.update(transform=1, scale=1.5)
        self.external["x"] = 720
        desktop.validate(desktop.snapshot(self.screens), self.screens, "")
        self.external["x"] = 719
        with self.assertRaises(ValueError):
            desktop.validate(desktop.snapshot(self.screens), self.screens, "")

    def test_reject_invalid_layouts(self):
        for values in [{"scale": 0}, {"modeStr": "garbage"}, {"cm": 'abc"'}, {"mirror": "none"},
                       {"vrr": 9}, {"transform": 12}, {"bitdepth": 99}]:
            layout = desktop.snapshot(self.screens)
            layout[1].update(values)
            with self.subTest(values=values), self.assertRaises(ValueError):
                desktop.validate(layout, self.screens, "")
        with self.assertRaises(ValueError):
            desktop.validate(desktop.snapshot(self.screens), [self.laptop], "")
        with self.assertRaises(ValueError):
            desktop.validate([dict(output=m["name"], disabled=True) for m in self.screens], self.screens, "")

    def test_save_hotplug_forget(self):
        import json
        with tempfile.TemporaryDirectory() as tmp, mock.patch.object(desktop, "STATE", Path(tmp)), \
                mock.patch.object(desktop, "PROFILES", Path(tmp) / "test.json"), \
                mock.patch.object(desktop, "run", return_value=json.dumps(self.screens)) as run:
            self.assertTrue(desktop.profiles("save", "eDP-1")["matches"])
            run.return_value = json.dumps([self.laptop])
            self.assertIsNone(desktop.profiles("auto")["profile"])
            self.assertEqual(desktop.profiles("save")["count"], 2)
            self.external["x"] = 2000
            run.return_value = json.dumps(self.screens)
            target = desktop.profiles("auto")
            self.assertFalse(target["matches"])
            self.assertEqual(target["profile"]["monitors"][1]["x"], 1920)
            self.assertEqual(desktop.profiles("forget")["count"], 1)


class GuardTests(TestCase):
    def test_power_stays_with_logind(self):
        # An E14 emits a single synthetic KEY_POWER pair after a hold.
        # Treating that pair as a tap suppresses the normal shutdown.
        hypr = ROOT / "hypr/hyprland"
        bindings = (hypr / "keybinds.lua").read_text()
        self.assertNotIn('hl.bind("XF86PowerOff"', bindings)
        self.assertNotIn('hl.bind("code:124"', bindings)
        self.assertNotIn("power-key.sh", (hypr / "execs.lua").read_text())
        self.assertIn('hl.bind("SUPER + ALT + L", hl.dsp.exec_cmd(ambientLock)', bindings)
        self.assertIn("lock aod || loginctl lock-session", bindings)

    def test_bindings(self):
        files = [ROOT / "hypr" / subdir / "keybinds.lua" for subdir in ("hyprland", "custom")]
        text = "".join(p.read_text() for p in files).replace(" ", "")
        for key in ["N", "T", "Return"]:
            self.assertEqual(text.count(f'hl.bind("SUPER+{key}"'), 1)
        self.assertNotIn("killall", text)
