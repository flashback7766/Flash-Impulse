"""Structural checks for the shell. Runtime interaction still needs Quickshell."""
from pathlib import Path
import re
import unittest

SHELL = Path(__file__).resolve().parents[1] / "dots/.config/quickshell/flash-impulse"
PAGES = SHELL / "modules/settings/pages"


class ShellChecks(unittest.TestCase):
    def test_settings_navigation(self):
        source = (SHELL / "settings.qml").read_text()
        ids = re.findall(r'^\s+id: "([^"]+)"', source, re.M)
        components = re.findall(r'component: "(modules/settings/pages/[^"]+)"', source)
        self.assertEqual(len(ids), len(set(ids)))
        self.assertEqual(len(ids), len(components))
        self.assertEqual({SHELL / f for f in components}, set(PAGES.glob("*.qml")))

    def test_distro_icons_are_bundled(self):
        service = (SHELL / "services/SystemInfo.qml").read_text()
        icons = set(re.findall(r'distroIcon\s*(?:=|:)\s*"([^"]+)"', service))
        self.assertIn("linux-symbolic", icons)
        for icon in icons:
            self.assertTrue((SHELL / "assets/icons" / (icon + ".svg")).is_file(), icon)

    def test_orientation_independent_bar_commands(self):
        sources = [p.read_text() for p in SHELL.rglob("*.qml")]
        for command in ["bar", "barOpen", "barClose", "barToggle"]:
            key = "target" if command == "bar" else "name"
            marker = f'{key}: "{command}"'
            self.assertEqual(sum(s.count(marker) for s in sources), 1, command)

    def test_settings_have_consumer_candidates(self):
        # A missing token catches orphaned controls even when a consumer uses
        # a local alias. Its presence alone cannot establish correct behavior.
        settings = "\n".join(p.read_text() for p in PAGES.glob("*.qml"))
        keys = set(re.findall(r'Config\.options\.([\w.]+)', settings.replace("?.", ".")))
        words = set()
        for p in SHELL.rglob("*"):
            if p.suffix not in {".qml", ".js", ".py", ".sh"} or PAGES in p.parents:
                continue
            if p.name in {"Config.qml", "settings.qml"}:
                continue
            words.update(re.findall(r'\w+', p.read_text()))
        self.assertFalse([key for key in sorted(keys) if key.split(".")[-1] not in words])
