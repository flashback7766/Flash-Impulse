"""Storage policy tests. No connection to a user's Secret Service."""
import importlib.util
import json
from pathlib import Path
from types import SimpleNamespace
import unittest
from unittest.mock import Mock

SCRIPT = Path(__file__).resolve().parents[1] / "dots/.config/quickshell/flash-impulse/scripts/keyring/storage.py"
spec = importlib.util.spec_from_file_location("storage", SCRIPT)
storage = importlib.util.module_from_spec(spec)
spec.loader.exec_module(storage)


def item(modified, data, locked=False):
    return SimpleNamespace(get_modified=lambda: modified, get_created=lambda: modified,
                           get_object_path=lambda: f"/entry/{modified}",
                           get_locked=lambda: locked,
                           get_secret=lambda: SimpleNamespace(get_text=lambda: data))


class KeyringTests(unittest.TestCase):
    def setUp(self):
        self.rows = []
        self.service = Mock()
        self.service.search_sync.side_effect = lambda schema, attrs, flags, token: [
            it for attributes, it in self.rows if attrs == attributes]
        self.secret = SimpleNamespace(
            SearchFlags=SimpleNamespace(ALL=1, LOAD_SECRETS=2, UNLOCK=4),
            ServiceFlags=SimpleNamespace(OPEN_SESSION=1),
            Service=SimpleNamespace(get_sync=lambda *args: self.service),
            COLLECTION_DEFAULT="default", password_store_sync=Mock())

    def test_translated_duplicates_keep_newest_per_slot(self):
        older = {"apiKeys": {"gone": "previous", "gemini": "first", "keep": "second"}}
        newer = {"apiKeys": {"gone": "", "gemini": "replacement", "opencode-go": "test"}}
        self.rows = [(storage.APP, item(3, json.dumps(newer))),
                     (storage.APP, item(1, json.dumps(older)))]
        data = storage.use_service(self.secret, [], False)
        self.assertEqual(data["apiKeys"], dict(newer["apiKeys"], keep="second"))
        self.secret.password_store_sync.assert_not_called()

    def test_canonical_record_does_not_revive_legacy_keys(self):
        self.rows = [(storage.CURRENT, item(1, '{"apiKeys":{"a":""}}')),
                     (storage.APP, item(2, '{"apiKeys":{"a":"old","b":"old"}}'))]
        self.assertEqual(storage.use_service(self.secret, [], False), {"apiKeys": {"a": ""}})

    def test_locked_or_damaged_data_is_never_overwritten(self):
        for row in (item(1, "{}", True), item(2, "truncated"), item(3, '{"apiKeys":[]}')):
            self.rows = [(storage.APP, row)]
            with self.assertRaises(storage.StorageError):
                storage.use_service(self.secret, [{"path": ["apiKeys", "test"], "value": "demo"}], False)
            self.secret.password_store_sync.assert_not_called()

    def test_update_merges_and_checks_the_write(self):
        self.rows = [(storage.LEGACY, item(1, '{"googleCloud":{"other":1},"apiKeys":{"a":"first"}}'))]

        def store(schema, attrs, collection, label, data, token):
            self.assertEqual(attrs, {"application": "flash-impulse", "purpose": "credentials-v1"})
            self.rows.append((attrs, item(2, data)))
            return True

        patch = [{"path": ["apiKeys", "opencode-go"], "value": "new"}]
        with self.assertRaises(storage.StorageError):
            storage.use_service(self.secret, patch, False)
        self.secret.password_store_sync.side_effect = store
        result = storage.use_service(self.secret, patch, False)
        self.assertEqual(result, {"googleCloud": {"other": 1}, "apiKeys": {"a": "first", "opencode-go": "new"}})
        self.assertEqual(result, storage.use_service(self.secret, [], False))

    def test_empty_first_read_does_not_store_anything(self):
        self.assertEqual(storage.use_service(self.secret, [], False), {})
        self.secret.password_store_sync.assert_not_called()
