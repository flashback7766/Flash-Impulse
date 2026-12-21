"""One event-driven tmux control client per desktop terminal."""
import hashlib
import json
import os
import re
import selectors
import subprocess
import sys
import time
from collections import deque
from pathlib import Path

from ansi import render
from graphics import Graphics
import mouse


def emit(**data):
    print(json.dumps(data, ensure_ascii=False), flush=True)


def socket_path(output):
    # A private server keeps the user's normal tmux sessions and config isolated.
    name = hashlib.sha256(output.encode()).hexdigest()[:16]
    return str(Path(os.environ["XDG_RUNTIME_DIR"]) / ("fi-term-" + name))


class Terminal:
    def __init__(self, output, cols, rows):
        self.cols, self.rows = cols, rows
        self.offset = self.history = 0
        self.x = self.y = -1
        self.alternate = self.app_cursor = self.busy = False
        self.dirty = True
        self.next_frame = 0
        self.graphics = Graphics()
        self.mode = 0
        self.sgr = False
        self.pending = deque(["start"])
        self.block = None
        self.process = subprocess.Popen(
            ["tmux", "-u", "-S", socket_path(output), "-f", "/dev/null", "-C",
             "new-session", "-A", "-s", "desktop", "-x", str(cols), "-y", str(rows)],
            stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
            cwd=Path.home(), env={k: v for k, v in os.environ.items() if k != "TMUX"})
        self.command("set-option status off")
        self.resize(cols, rows)

    def command(self, command, kind="ack"):
        self.pending.append(kind)
        self.process.stdin.write(command.encode("ascii") + b"\n")
        self.process.stdin.flush()

    def resize(self, cols, rows):
        self.cols = max(10, min(int(cols), 350))
        self.rows = max(3, min(int(rows), 150))
        self.graphics.cols, self.graphics.rows = self.cols, self.rows
        self.command(f"refresh-client -C {self.cols}x{self.rows}")
        self.command(f"resize-window -x {self.cols} -y {self.rows}")
        self.offset = 0
        self.dirty = True

    def handle(self, msg):
        if "cols" in msg:
            self.resize(msg["cols"], msg["rows"])
        if "cell" in msg:
            self.graphics.cell = tuple(max(1, float(v)) for v in msg["cell"])
        if "mouse" in msg and not self.offset:
            m = msg["mouse"]
            data = mouse.encode(self.mode, self.sgr, m["button"], m["action"],
                                min(self.cols, max(1, m["x"])), min(self.rows, max(1, m["y"])), m["mods"])
            if data:
                self.command("send-keys -H " + (data * max(1, min(12, m.get("count", 1)))).hex(" "))
        if "scroll" in msg:
            step = int(msg["scroll"])
            if self.alternate:
                self.keys(("\x1b[A" if step > 0 else "\x1b[B") * min(abs(step), 12))
            else:
                self.offset = max(0, min(self.offset + step, self.history))
                self.dirty = True
        if "key" in msg:
            self.keys(msg["key"])
        if "paste" in msg:
            # tmux -p adds bracketed paste only when enabled by the program.
            data = msg["paste"].replace("\x1b", "").replace("\x00", "").encode()[:65536]
            if data:
                escaped = "".join("\\%03o" % b for b in data)
                self.command('set-buffer -b fi "' + escaped + '"')
                self.command("paste-buffer -pr -d -b fi")
                self.offset = 0
                self.dirty = True

    def keys(self, text):
        if self.app_cursor:
            text = re.sub(r"\x1b\[([ABCDHF])", "\x1bO\\1", text)
        if text:
            # Hex encodes even control characters, quotes and tmux command separators.
            self.command("send-keys -H " + text.encode()[:4096].hex(" "))
            if self.offset:
                self.offset = 0
                self.dirty = True

    def frame(self):
        self.busy = True
        self.dirty = False
        self.next_frame = time.monotonic() + 1 / 45
        self.command('display-message -p "#{cursor_x} #{cursor_y} #{cursor_flag} '
                     '#{alternate_on} #{keypad_cursor_flag} #{history_size} '
                     '#{mouse_standard_flag} #{mouse_button_flag} #{mouse_all_flag} #{mouse_sgr_flag}"', "meta")

    def line(self, line):
        if self.block is not None:
            if line not in ("%end " + self.block, "%error " + self.block):
                self.lines.append(line)
                return
            self.block = None
            kind = self.pending.popleft() if self.pending else None
            if kind == "meta":
                if self.lines and len(self.lines[0].split()) == 10:
                    x, y, shown, alt, app, history, standard, button, motion, sgr = map(int, self.lines[0].split())
                    self.alternate, self.app_cursor = bool(alt), bool(app)
                    self.mode = 1003 if motion else 1002 if button else 1000 if standard else 0
                    self.sgr = bool(sgr)
                    self.graphics.x, self.graphics.y = x, y
                    self.history = history
                    self.offset = 0 if alt else min(history, self.offset)
                    self.x, self.y = (x, y) if shown and not self.offset else (-1, -1)
                self.command(f"capture-pane -p -e -S {-self.offset} -E {self.rows-1-self.offset}", "screen")
            elif kind == "screen":
                self.busy = False
                extra = {}
                if self.graphics.changed:
                    extra["images"] = self.graphics.items
                    self.graphics.changed = False
                emit(html=render(self.lines, self.x, self.y), offset=self.offset,
                     alt=self.alternate, mode=self.mode, **extra)
        elif line.startswith("%begin "):
            self.block = line[7:]
            self.lines = []
        elif line.startswith(("%output ", "%layout-change ", "%window-pane-changed ")):
            if line.startswith("%output "):
                data = line.split(" ", 2)[-1].encode()
                data = re.sub(rb"\\([0-7]{3})", lambda m: bytes([int(m[1], 8)]), data)
                self.graphics.feed(data)
            self.dirty = True

    def run(self):
        buffers = {}
        with selectors.DefaultSelector() as selector:
            for stream in (sys.stdin.buffer, self.process.stdout):
                selector.register(stream, selectors.EVENT_READ)
                buffers[stream] = b""
            while True:
                timeout = None
                if self.dirty and not self.busy:
                    timeout = max(0, self.next_frame - time.monotonic())
                    if not timeout:
                        self.frame()
                        timeout = None
                for key, _ in selector.select(timeout):
                    stream = key.fileobj
                    data = os.read(stream.fileno(), 65536)
                    if not data:
                        return
                    lines = (buffers[stream] + data).split(b"\n")
                    buffers[stream] = lines.pop()
                    for raw in lines:
                        line = raw.decode(errors="replace")
                        if stream is self.process.stdout:
                            self.line(line)
                        else:
                            self.handle(json.loads(line))


if __name__ == "__main__":
    try:
        Terminal(sys.argv[1], int(sys.argv[2]), int(sys.argv[3])).run()
    except FileNotFoundError:
        emit(missing=True)
    except BrokenPipeError:
        pass
