"""Bounded, inline-only image transport from tmux control-mode output."""
import base64
import io
import re
import zlib

LIMIT = 6 * 1024 * 1024
PIXELS = 2048 * 2048


def png(data, fmt=100, width=0, height=0):
    from PIL import Image
    if fmt in (24, 32):
        if min(width, height) < 1 or width * height > PIXELS:
            raise ValueError
        img = Image.frombytes("RGB" if fmt == 24 else "RGBA", (width, height), data)
    elif fmt == 100:
        img = Image.open(io.BytesIO(data), formats=("PNG", "JPEG", "GIF", "WEBP"))
        if img.width * img.height > PIXELS:
            raise ValueError
        img = img.convert("RGBA")
    else:
        raise ValueError
    img.thumbnail((2048, 2048))
    out = io.BytesIO()
    img.save(out, "PNG", compress_level=2)
    if out.tell() > LIMIT:
        raise ValueError
    return img.width, img.height, base64.b64encode(out.getvalue()).decode()


class Graphics:
    def __init__(self):
        self.pending = bytearray()
        self.chunk = bytearray()
        self.options = {}
        self.cache = {}
        self.items = []
        self.changed = False
        self.x = self.y = 0
        self.cols, self.rows = 80, 24
        self.cell = (8, 20)

    def clear(self):
        self.chunk.clear()
        self.options.clear()
        if self.items:
            self.items.clear()
            self.changed = True

    def place(self, image, cols=0, rows=0, ident=0):
        w, h, encoded = image
        cw, ch = self.cell
        width = cols or (rows * ch * w / h / cw if rows else w / cw)
        height = rows or width * cw * h / w / ch
        scale = min(1, (self.cols - self.x) / width, (self.rows - self.y) / height)
        if scale <= 0:
            return
        self.items.append(dict(x=self.x, y=self.y, w=width*scale, h=height*scale,
                               ident=ident, src="data:image/png;base64," + encoded))
        while len(self.items) > 12 or sum(len(i["src"]) for i in self.items) > 2*LIMIT:
            self.items.pop(0)
        self.changed = True

    def kitty(self, packet):
        header, _, data = packet.partition(b";")
        if len(header) > 512:
            raise ValueError
        opts = dict(field.split("=", 1) for field in header.decode("ascii").split(",") if "=" in field)
        if self.chunk:
            opts = {**self.options, **opts}
        action = opts.get("a", "t")
        ident = int(opts.get("i", "0"))
        if action == "d":
            if opts.get("d", "a").lower() == "i":
                self.items = [i for i in self.items if i["ident"] != ident]
                self.changed = True
                if opts["d"] == "I":
                    self.cache.pop(ident, None)
            else:
                self.clear()
                if opts.get("d") == "A":
                    self.cache.clear()
            return
        if action == "p":
            image = self.cache[ident]
        elif action in ("T", "t") and opts.get("t", "d") == "d":
            self.chunk.extend(data)
            if len(self.chunk) > LIMIT:
                raise ValueError
            if opts.get("m") == "1":
                self.options = opts
                return
            raw = base64.b64decode(self.chunk, validate=True)
            self.chunk.clear()
            if opts.get("o") == "z":
                decoder = zlib.decompressobj()
                raw = decoder.decompress(raw, PIXELS*4)
                if not decoder.eof:
                    raise ValueError
            image = png(raw, int(opts.get("f", "32")), int(opts.get("s", 0)), int(opts.get("v", 0)))
            if ident:
                self.cache[ident] = image
                while len(self.cache) > 16 or sum(len(v[2]) for v in self.cache.values()) > LIMIT*2:
                    del self.cache[next(iter(self.cache))]
            if action == "t":
                return
        else:
            return
        self.place(image, int(opts.get("c", 0)), int(opts.get("r", 0)), ident)

    def packet(self, seq):
        if seq.startswith(b"_G"):
            self.kitty(seq[2:])
        elif seq.startswith(b"]1337;File="):
            header, data = seq.split(b":", 1)
            if b"inline=1" not in header or len(header) > 1024:
                return
            sizes = dict(re.findall(rb"(width|height)=(\d+)(?:;|$)", header))
            self.place(png(base64.b64decode(data, validate=True)),
                       int(sizes.get(b"width", 0)), int(sizes.get(b"height", 0)))
        elif re.match(rb"P[0-9;]*q", seq):
            from sixel import decode
            self.place(png(decode(seq.split(b"q", 1)[1])))

    def feed(self, data):
        # Reassemble split APC, OSC and DCS strings. tmux passthrough doubles ESC.
        # Avoid rescanning the whole image on each control-mode packet.
        if (self.pending.startswith((b"\x1b_", b"\x1b]", b"\x1bP"))
                and b"\x1b" not in data and b"\x07" not in data and not self.pending.endswith(b"\x1b")):
            if len(self.pending) + len(data) <= LIMIT:
                self.pending.extend(data)
            else:
                self.pending.clear()
            return
        data = bytes(self.pending) + data
        self.pending.clear()
        pos = 0
        while pos < len(data):
            start = data.find(b"\x1b", pos)
            text = data[pos:] if start < 0 else data[pos:start]
            if text:
                lines = text.split(b"\n")
                self.y = min(self.rows-1, self.y + len(lines)-1)
                last = lines[-1]
                self.x = min(self.cols-1, (0 if b"\r" in last else self.x) +
                             len(last.split(b"\r")[-1].decode(errors="ignore")))
            if start < 0:
                return
            pos = start+2
            kind = data[start+1:pos]
            if not kind:
                break
            if kind == b"[":
                m = re.compile(rb"[0-?]*[ -/]*[@-~]").match(data, pos)
                if not m:
                    break
                code = m[0]
                pos = m.end()
                if code in (b"2J", b"3J", b"?1049l", b"?1049h") or (code in (b"J", b"0J") and not (self.x or self.y)):
                    self.clear()
                elif re.fullmatch(rb"\d{0,4};?\d{0,4}[Hf]", code):
                    row, _, col = code[:-1].partition(b";")
                    self.x = max(0, int(col or 1)-1)
                    self.y = max(0, int(row or 1)-1)
            elif kind in (b"_", b"]", b"P"):
                wrapped = data.startswith(b"Ptmux;", start+1)
                end = data.find(b"\x1b\\", pos)
                if wrapped:
                    while end > pos and data[end-1] == 27:
                        end = data.find(b"\x1b\\", end+2)
                bell = data.find(b"\x07", pos) if kind == b"]" else -1
                if bell >= 0 and (end < 0 or bell < end):
                    end, pos = bell, bell+1
                elif end >= 0:
                    pos = end+2
                else:
                    break
                seq = data[start+1:end]
                try:
                    if wrapped:
                        seq = seq[6:].replace(b"\x1b\x1b", b"\x1b").removeprefix(b"\x1b").removesuffix(b"\x1b\\")
                    self.packet(seq)
                except Exception:
                    # Bad image data must never terminate the shell client.
                    self.chunk.clear()
            elif kind == b"c":
                self.clear()
        else:
            return
        if len(data)-start <= LIMIT:
            self.pending.extend(data[start:])
