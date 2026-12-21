import base64
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "dots/.config/quickshell/flash-impulse/scripts/desktop/terminal"))
from graphics import Graphics
from mouse import encode


class ProtocolTest(unittest.TestCase):
    def test_mouse(self):
        self.assertEqual(encode(0, True, 0, "press", 1, 2, 0), b"")
        self.assertEqual(encode(1000, True, 1, "move", 1, 2, 0), b"")
        self.assertEqual(encode(1002, True, 0, "move", 10, 5, 0), b"\033[<32;10;5M")
        self.assertEqual(encode(1003, True, 3, "move", 2, 3, 0), b"\033[<35;2;3M")
        self.assertEqual(encode(1000, True, 2, "release", 2, 3, 8), b"\033[<10;2;3m")
        self.assertEqual(encode(1000, False, 65, "press", 2, 3, 0), b'\033[Ma"#')

    def test_inline(self):
        g = Graphics()
        for byte in b"\033[2;3H\033_Ga=T,f=24,s=1,v=1,i=7,m=1;/w\033\\\033_Gm=0;AA\033\\":
            g.feed(bytes([byte]))
        self.assertEqual((g.items[0]["x"], g.items[0]["y"]), (2, 1))
        encoded = g.items[0]["src"].split(",")[1].encode()
        self.assertTrue(base64.b64decode(encoded).startswith(b"\x89PNG"))
        g.feed(b"\033_Ga=d,d=i,i=7\033\\")
        self.assertFalse(g.items)
        g.feed(b"\033_Ga=p,i=7\033\\")
        g.feed(b"\033]1337;File=inline=1:" + encoded + b"\007")
        g.feed(b"\033Pq#1;2;0;80;60#1!12~\033\\")
        self.assertEqual(len(g.items), 3)
        g.feed(b"\033[2J")
        g.feed(b"\033_Ga=T,t=f,f=100;" + encoded + b"\033\\")
        g.feed(b"\033_Ga=T,f=24,s=50000,v=50000;AAAA\033\\")
        self.assertFalse(g.items)
