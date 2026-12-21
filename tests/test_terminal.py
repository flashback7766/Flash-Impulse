import json
import os
import selectors
import shutil
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path

TERMINAL = Path(__file__).resolve().parents[1] / "dots/.config/quickshell/flash-impulse/scripts/desktop/terminal"


@unittest.skipUnless(shutil.which("tmux"), "tmux is required")
class TerminalTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.start()

    def start(self):
        self.proc = subprocess.Popen(
            [sys.executable, "-B", "-u", TERMINAL / "bridge.py", "test", "80", "15"],
            env=dict(os.environ, HOME=self.temp.name, SHELL="/bin/sh", XDG_RUNTIME_DIR=self.temp.name,
                     ENV="", BASH_ENV="", PS1="ready> "),
            stdin=subprocess.PIPE, stdout=subprocess.PIPE)
        self.buffer = b""
        self.addCleanup(self.stop)

    def stop(self):
        if not self.proc.stdin.closed:
            self.proc.stdin.close()
            self.proc.wait(timeout=3)
            self.proc.stdout.close()
        for socket in Path(self.temp.name).glob("fi-term-*"):
            subprocess.run(["tmux", "-S", socket, "kill-server"], stderr=subprocess.DEVNULL)

    def send(self, **data):
        self.proc.stdin.write(json.dumps(data).encode() + b"\n")
        self.proc.stdin.flush()

    def wait(self, needle):
        deadline = time.monotonic() + 5
        last = ""
        with selectors.DefaultSelector() as selector:
            selector.register(self.proc.stdout, selectors.EVENT_READ)
            while time.monotonic() < deadline:
                if b"\n" not in self.buffer:
                    if not selector.select(0.2):
                        continue
                    chunk = os.read(self.proc.stdout.fileno(), 65536)
                    self.assertTrue(chunk, "unexpected shell exit")
                    self.buffer += chunk
                    continue
                line, self.buffer = self.buffer.split(b"\n", 1)
                last = json.loads(line)["html"]
                if needle in last:
                    return last
        self.fail(f"Missing {needle!r} in {last!r}")

    def test_interactive(self):
        self.wait("ready")
        self.send(key="echo $((312 * 2))\r")
        self.wait("624")
        self.send(cols=66, rows=12)
        self.send(key="stty size\r")
        self.wait("12 66")
        self.send(paste="echo 'привет <b>&'")
        self.send(key="\r")
        self.wait("привет &lt;b&gt;&amp;")
        self.send(key="n=47; seq 1 60\r")
        self.wait("60")
        self.send(scroll=500)
        self.wait("624")
        self.proc.stdin.close()
        self.proc.wait(timeout=3)
        self.proc.stdout.close()
        self.start()
        self.send(key="echo $((n+42))\r")
        self.wait("89")
