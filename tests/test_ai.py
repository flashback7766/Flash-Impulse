import base64
from http.server import BaseHTTPRequestHandler, HTTPServer
import json
import os
from pathlib import Path
import sys
import tempfile
import threading
import unittest
from unittest import mock

AI_DIR = Path(__file__).resolve().parents[1] / "dots/.config/quickshell/flash-impulse/scripts/ai"
sys.path.insert(0, str(AI_DIR))
import provider_catalog
import read_attachment
import save_snippet
sys.path.pop(0)

DUMMY_KEY = "dummy-test-key"


class _LocalServer:
    def __init__(self):
        self.routes, self.seen = {}, []
        srv = self

        class Handler(BaseHTTPRequestHandler):
            def do_GET(self):
                srv.seen.append((self.path, {k.lower(): v for k, v in self.headers.items()}))
                status, body, extra = srv.routes.get(self.path, (404, b"{}", {}))
                self.send_response(status)
                for k, v in extra.items():
                    self.send_header(k, v)
                self.send_header("Content-Length", str(len(body)))
                self.end_headers()
                self.wfile.write(body)

            def log_message(self, *_):
                pass

        self.httpd = HTTPServer(("127.0.0.1", 0), Handler)
        self.url = f"http://127.0.0.1:{self.httpd.server_port}"
        self.thread = threading.Thread(target=self.httpd.serve_forever, args=(0.05,), daemon=True)
        self.thread.start()

    def close(self):
        self.httpd.shutdown()
        self.thread.join(timeout=2)
        self.httpd.server_close()


class TestProviderCatalog(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.srv = _LocalServer()

    @classmethod
    def tearDownClass(cls):
        cls.srv.close()

    def setUp(self):
        self.srv.routes.clear()
        self.srv.seen.clear()

    def _route(self, path, body, status=200, extra=None):
        raw = body if isinstance(body, bytes) else json.dumps(body).encode("utf-8")
        self.srv.routes[path] = (status, raw, extra or {})

    def _run(self, fmt="openai", **kw):
        return provider_catalog.run({"format": fmt, "baseUrl": self.srv.url, **kw})

    def test_success_openai_and_ollama(self):
        self._route("/models", {"data": [
            {"id": "gpt-4o", "display_name": "GPT-4o", "context_length": 128000},
            {"id": "same", "name": "same"}, {"id": "  "}, {"id": "bad\nid"},
        ]})
        res = self._run("openai", baseUrl=f" {self.srv.url}/ ", key=DUMMY_KEY)
        self.assertEqual(res, {
            "models": [{"id": "gpt-4o", "name": "GPT-4o", "contextWindow": 128000}, {"id": "same", "name": ""}],
            "truncated": False,
        })
        path, hdrs = self.srv.seen[-1]
        self.assertEqual((path, hdrs["authorization"], hdrs["accept"], hdrs["user-agent"]),
                         ("/models", f"Bearer {DUMMY_KEY}", "application/json", "Flash-Impulse"))

        self._route("/api/tags", {"models": [{"model": "llama3:8b", "max_model_len": 8192}, {"name": "mistral"}]})
        self.assertEqual(self._run("ollama"), {
            "models": [{"id": "llama3:8b", "name": "", "contextWindow": 8192}, {"id": "mistral", "name": ""}],
            "truncated": False,
        })
        self.assertNotIn("authorization", self.srv.seen[-1][1])

    def test_headers_pagination_dedupe(self):
        self._route("/models", {"models": [
            {"name": "models/g1", "displayName": "G1", "inputTokenLimit": 32768,
             "supportedGenerationMethods": ["generateContent"]},
            {"name": "models/emb", "supportedGenerationMethods": ["embedContent"]},
        ], "nextPageToken": "p2"})
        self._route("/models?pageToken=p2", {"models": [
            {"name": "models/g1", "displayName": "Dup"}, {"name": "models/g2", "displayName": "G2"},
        ]})
        self.assertEqual(self._run("gemini", key=DUMMY_KEY), {
            "models": [{"id": "g1", "name": "G1", "contextWindow": 32768}, {"id": "g2", "name": "G2"}],
            "truncated": False,
        })
        self.assertEqual([p for p, _ in self.srv.seen], ["/models", "/models?pageToken=p2"])
        self.assertEqual(self.srv.seen[0][1]["x-goog-api-key"], DUMMY_KEY)
        self.assertNotIn("authorization", self.srv.seen[0][1])

        self.setUp()
        self._route("/models", {"data": [{"id": "c1", "display_name": "C1", "max_input_tokens": 200000}],
                                "has_more": True, "last_id": "c1"})
        self._route("/models?after_id=c1", {"data": [{"id": "c1", "display_name": "Dup"},
                                                     {"id": "c2", "display_name": "C2"}], "has_more": False})
        self.assertEqual(self._run("anthropic", key=DUMMY_KEY), {
            "models": [{"id": "c1", "name": "C1", "contextWindow": 200000}, {"id": "c2", "name": "C2"}],
            "truncated": False,
        })
        hdrs = self.srv.seen[0][1]
        self.assertEqual((hdrs["x-api-key"], hdrs["anthropic-version"]), (DUMMY_KEY, "2023-06-01"))
        self.assertNotIn("authorization", hdrs)

        self.setUp()
        self._route("/models", {"models": [{"name": "models/m1"}], "nextPageToken": "lp"})
        self._route("/models?pageToken=lp", {"models": [{"name": "models/m2"}], "nextPageToken": "lp"})
        res = self._run("gemini")
        self.assertEqual((res["truncated"], [m["id"] for m in res["models"]], len(self.srv.seen)),
                         (True, ["m1", "m2"], 2))

    def test_http_and_json_errors(self):
        self._route("/models", b'{"secret":"do-not-leak"}', status=401)
        self.assertEqual(self._run(key=DUMMY_KEY), {"error": "http", "status": 401})
        self._route("/models", b"boom", status=500)
        self.assertEqual(self._run(), {"error": "http", "status": 500})
        for body in (b"{bad", b"[]", b'{"data":"oops"}'):
            self._route("/models", body)
            self.assertEqual(self._run(), {"error": "response"})

    def test_check_only_and_no_redirects(self):
        self._route("/models", b"not-json")
        self.assertEqual(self._run(checkOnly=True), {"error": "response"})
        self._route("/models", {"data": [{"id": "m"}]})
        self.assertEqual(self._run(checkOnly=True), {"status": 200})
        self._route("/models", b"no", status=403)
        self.assertEqual(self._run(checkOnly=True), {"error": "http", "status": 403})
        self.srv.seen.clear()
        self._route("/models", b"", status=302, extra={"Location": f"{self.srv.url}/leak"})
        self._route("/leak", {"data": [{"id": "x"}]})
        self.assertEqual(self._run(key=DUMMY_KEY), {"error": "http", "status": 302})
        self.assertEqual([p for p, _ in self.srv.seen], ["/models"])

    def test_go_gateway_routes_and_features(self):
        body = {"data": [
            {"id": "deepseek-v4.1-flash", "name": "DeepSeek V4.1 Flash 1214", "type": "chat",
             "recommended_api": "chat-completions",
             "api": {"chat-completions": {"base_url": "https://ignored.invalid"}},
             "limit": {"context": 1000000},
             "capabilities": {"reasoning": {"effort": ["low", "high", "max"]}}},
            {"id": "gpt", "api": {"responses": {}}, "capabilities": {"temperature": False}},
            {"id": "gemini", "recommended_api": "interactions", "api": {"generate-content": {}, "interactions": {}}},
            {"id": "claude", "api": {"messages": {}}},
            {"id": "vector", "type": "embedding"}, {"id": "decision", "type": "decision"},
            {"id": "unsupported", "type": "chat", "api": {"unknown": {}}},
            {"id": "hidden", "active": False}, {"id": "speech", "capabilities": {"completion_chat": False}},
        ]}
        rows = list(provider_catalog.parse_models(body, "openai", opencode=True))
        self.assertEqual([r["apiFormat"] for r in rows], ["openai", "responses", "gemini", "anthropic"])
        self.assertEqual(rows[0]["efforts"], ["low", "high", "max"])
        self.assertEqual(rows[0]["contextWindow"], 1000000)
        self.assertFalse(rows[1]["temperature"])
        self.assertNotIn("ignored.invalid", json.dumps(rows))

    def test_bounded_catalogue(self):
        self._route("/models", {"data": [{"id": "m"}, {"id": "n"}]})
        with mock.patch.object(provider_catalog, "MAX_MODELS", 1):
            self.assertEqual(self._run(), {"models": [{"id": "m", "name": ""}], "truncated": True})
        with mock.patch.object(provider_catalog, "MAX_BYTES", 4):
            self.assertEqual(self._run(), {"error": "large"})

    def test_local_policy_and_validation(self):
        self._route("/models", {"data": []})
        self.assertEqual(self._run(baseUrl="https://example.invalid", localOnly=True), {"error": "address"})
        self.assertEqual(self._run(localOnly=True), {"models": [], "truncated": False})
        for bad_url in ("ftp://127.0.0.1", self.srv.url + "?a=1", "http://u@127.0.0.1:80"):
            self.assertEqual(self._run(baseUrl=bad_url), {"error": "address"})
        self.assertEqual(self._run("other"), {"error": "format"})
        self.assertEqual(self._run(key="bad\nkey"), {"error": "key"})


class TestSaving(unittest.TestCase):
    def test_unique_name_and_safe_path(self):
        with tempfile.TemporaryDirectory() as folder:
            downloads = Path(folder, "downloads")
            initial = save_snippet.save(downloads, "../dir/hello.py", b"original")
            self.assertEqual(initial, downloads / "hello.py")
            linked = downloads / "hello (1).py"
            linked.symlink_to(initial)
            data = "пример\n".encode() * 16000
            result = save_snippet.save(downloads, r"..\hello.py", data)
            self.assertEqual(initial.read_bytes(), b"original")
            self.assertEqual(result.read_bytes(), data)
            self.assertEqual(result, downloads / "hello (2).py")
            self.assertEqual(result.stat().st_mode & 0o777, 0o600)
            self.assertEqual(save_snippet.save(downloads, "..", b"ok").name, "code.txt")


class TestReadAttachment(unittest.TestCase):
    def setUp(self):
        self.td = tempfile.TemporaryDirectory()
        self.addCleanup(self.td.cleanup)

    def _write(self, name, data):
        path = os.path.join(self.td.name, name)
        with open(path, "wb") as f:
            f.write(data)
        return path

    def test_utf8_cut_and_text_errors(self):
        res = read_attachment.read_attachment(self._write("s.txt", "\ufeffhello\n".encode("utf-8")))
        self.assertEqual((res["text"], res["truncated"], res["mime"].startswith("text/")), ("hello\n", False, True))
        cut = self._write("cut.txt", b"a" * (read_attachment.TEXT_BYTES - 1) + "é".encode("utf-8") + b"z")
        res = read_attachment.read_attachment(cut)
        self.assertEqual((res["truncated"], res["text"]), (True, "a" * (read_attachment.TEXT_BYTES - 1)))
        self.assertEqual(read_attachment.read_attachment(self._write("e.txt", b"")), {"error": "empty"})
        self.assertEqual(read_attachment.read_attachment(self._write("n.bin", b"a\x00b")), {"error": "binary"})
        self.assertEqual(read_attachment.read_attachment(self._write("bad.txt", b"hi\xff")), {"error": "binary"})

    def test_fifo_nonblocking(self):
        fifo = os.path.join(self.td.name, "pipe")
        os.mkfifo(fifo)
        self.assertEqual(read_attachment.read_attachment(fifo), {"error": "regular"})

    def test_pdf_and_limits(self):
        pdf = b"%PDF-1.4\n%\xe2\xe3\xcf\xd3\n1 0 obj<<>>endobj\n%%EOF\n"
        ok, over = self._write("ok.pdf", pdf), self._write("over.pdf", pdf + b"\n")
        res = read_attachment.read_attachment(ok)
        self.assertEqual((res["mime"], base64.b64decode(res["data"])), ("application/pdf", pdf))
        with mock.patch.object(read_attachment, "INLINE_BYTES", len(pdf)):
            self.assertEqual(read_attachment.read_attachment(ok)["mime"], "application/pdf")
            self.assertEqual(read_attachment.read_attachment(over), {"error": "size"})
        big = self._write("big.pdf", pdf)
        with open(big, "r+b") as f:
            f.truncate(read_attachment.INLINE_BYTES + 1)
        self.assertEqual(read_attachment.read_attachment(big), {"error": "size"})


if __name__ == "__main__":
    unittest.main()
