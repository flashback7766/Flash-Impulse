"""Check handbook links, settings pages and IPC tables without network access."""
import json
from pathlib import Path
import re
import unittest
from urllib.parse import unquote, urlsplit


ROOT = Path(__file__).resolve().parents[1]
SHELL = ROOT / "dots/.config/quickshell/flash-impulse"
DOCS = ROOT / "docs"


def pages():
    # Exclude runtime prompt Markdown and third-party submodules.
    for directory in (ROOT, ROOT / ".github", ROOT / "brand", ROOT / "licenses",
                      SHELL / "defaults/ai", SHELL / "assets/icons/fluent"):
        yield from directory.glob("*.md")
    for directory in (ROOT / "sdata", ROOT / "dots-extra"):
        # Local package builds can leave entire upstream checkouts below here.
        yield from directory.glob("*.md")
        yield from directory.glob("*/*.md")
    for directory in (DOCS, SHELL / "translations/tools"):
        yield from directory.rglob("*.md")


def prose(path):
    return re.sub(r"^```.*?^```[ \t]*$", "", path.read_text(), flags=re.M | re.S)


def anchors(path):
    text = prose(path)
    names = set(re.findall(r'<a (?:name|id)="([^"]+)"', text))
    for title in re.findall(r"^#{1,6} +(.+)$", text, re.M):
        slug = re.sub(r"[^\w -]", "", title.lower()).strip().replace(" ", "-")
        names.add(slug)
    return names


def ipc_handlers():
    # Each IpcHandler closes at its opening indentation. Ignore comments and
    # unrelated functions elsewhere in the component.
    for path in SHELL.rglob("*.qml"):
        if "shapes" in path.parts:
            continue
        for _, body in re.findall(r"^([ \t]*)IpcHandler\s*\{(.*?)^\1\}", path.read_text(), re.M | re.S):
            target = re.search(r'^\s*target:\s*"(\w+)"', body, re.M)
            if target:
                for name, args in re.findall(r"^\s*function +(\w+)\(([^)]*)\)", body, re.M):
                    yield target[1], name, len(args.split(",")) if args.strip() else 0


def ipc_table(path):
    for targets, methods in re.findall(r"^\| (`[^|]+) \| (`[^|]+) \|", path.read_text(), re.M):
        for target in re.findall(r"`(\w+)`", targets):
            for method in re.findall(r"`([^`]+)`", methods):
                name, *args = method.split()
                yield target, name, len(args)


class DocumentationTests(unittest.TestCase):
    def test_local_links_and_images(self):
        for path in pages():
            text = prose(path)
            urls = re.findall(r"\]\(([^)\s]+)\)", text)
            urls += re.findall(r'\b(?:src|srcset|href)="([^"]+)"', text)
            for url in urls:
                parts = urlsplit(url)
                if parts.scheme or parts.netloc:
                    continue
                with self.subTest(page=str(path.relative_to(ROOT)), url=url):
                    dest = (path.parent / unquote(parts.path)).resolve() if parts.path else path
                    self.assertTrue(dest.is_relative_to(ROOT))
                    self.assertTrue(dest.exists(), f"Missing {dest}")
                    if parts.fragment and dest.suffix == ".md":
                        self.assertIn(unquote(parts.fragment), anchors(dest))

    def test_handbook_languages(self):
        for page in DOCS.glob("*.md"):
            if page.name == "ai-architecture.md":
                continue  # Contributor reference
            russian = DOCS / "ru" / page.name
            self.assertIn(f"](ru/{page.name})", page.read_text())
            self.assertIn(f"](../{page.name})", russian.read_text())
        for directory in (DOCS, DOCS / "ru"):
            # Both fragments are also addressed directly from QML.
            self.assertIn("screen-translator", anchors(directory / "system.md"))
            self.assertIn("setup", anchors(directory / "moon.md"))

    def test_settings_page_ids_and_labels(self):
        registry = re.findall(
            r'^\s+id: "(\w+)",\s*name: Translation\.tr\("([^"]+)"\)',
            (SHELL / "settings.qml").read_text(), re.M,
        )
        self.assertIn(("home", "Home"), registry)
        for language, directory in (("en_US", DOCS), ("ru_RU", DOCS / "ru")):
            with self.subTest(language=language):
                labels = json.loads((SHELL / "translations" / f"{language}.json").read_text())
                expected = [(key, labels.get(name) or name) for key, name in registry]
                rows = re.findall(r"^\| `(\w+)` \| ([^|]+?) \|", (directory / "settings.md").read_text(), re.M)
                self.assertEqual(expected, rows)

    def test_ipc_methods_and_argument_counts(self):
        handlers = set(ipc_handlers())
        self.assertIn(("lock", "mode", 0), handlers)
        for path in (DOCS / "ipc.md", DOCS / "ru/ipc.md"):
            with self.subTest(page=str(path.relative_to(ROOT))):
                self.assertEqual(handlers, set(ipc_table(path)))
