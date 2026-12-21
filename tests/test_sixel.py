"""Tests for sixel.decode."""

from __future__ import annotations

import io
import sys
import unittest

from PIL import Image

from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "dots/.config/quickshell/flash-impulse/scripts/desktop/terminal"))
import sixel


def _open_png(png_bytes: bytes) -> Image.Image:
    assert png_bytes[:8] == b"\x89PNG\r\n\x1a\n"
    img = Image.open(io.BytesIO(png_bytes))
    img.load()
    return img


class TestSixelDecode(unittest.TestCase):
    def test_single_column_bits_and_transparency(self) -> None:
        # '?' + (1 | 4 | 32) = 63 + 37 = 100 = 'd' -> bits 0, 2, 5 set
        payload = b"#1;2;100;0;0d"
        img = _open_png(sixel.decode(payload))
        self.assertEqual(img.mode, "RGBA")
        self.assertEqual(img.size, (1, 6))
        expected = [
            (255, 0, 0, 255),
            (0, 0, 0, 0),
            (255, 0, 0, 255),
            (0, 0, 0, 0),
            (0, 0, 0, 0),
            (255, 0, 0, 255),
        ]
        for y, rgba in enumerate(expected):
            self.assertEqual(img.getpixel((0, y)), rgba)

    def test_rgb_colors_and_selection(self) -> None:
        payload = (
            b"#1;2;100;0;0@"
            b"#2;2;0;50;100@"
            b"#1@"
            b"#3;2;150;0;0@"  # clamped to 100%
        )
        img = _open_png(sixel.decode(payload))
        self.assertEqual(img.size, (4, 6))
        self.assertEqual(img.getpixel((0, 0)), (255, 0, 0, 255))
        self.assertEqual(img.getpixel((1, 0)), (0, 128, 255, 255))
        self.assertEqual(img.getpixel((2, 0)), (255, 0, 0, 255))
        self.assertEqual(img.getpixel((3, 0)), (255, 0, 0, 255))
        # Unset rows remain transparent
        for x in range(4):
            self.assertEqual(img.getpixel((x, 1)), (0, 0, 0, 0))

    def test_hls_colors_dec_hue_convention(self) -> None:
        # DEC Sixel HLS: 0=Blue, 60=Magenta, 120=Red, 180=Yellow, 240=Green, 300=Cyan
        cases = [
            (0, 50, 100, (0, 0, 255, 255)),
            (60, 50, 100, (255, 0, 255, 255)),
            (120, 50, 100, (255, 0, 0, 255)),
            (180, 50, 100, (255, 255, 0, 255)),
            (240, 50, 100, (0, 255, 0, 255)),
            (300, 50, 100, (0, 255, 255, 255)),
            (360, 50, 100, (0, 0, 255, 255)),
            (120, 0, 100, (0, 0, 0, 255)),
            (120, 100, 100, (255, 255, 255, 255)),
            (120, 50, 0, (128, 128, 128, 255)),
        ]
        parts = []
        for idx, (h, l, s, _) in enumerate(cases, start=1):
            parts.append(f"#{idx};1;{h};{l};{s}@".encode())
        img = _open_png(sixel.decode(b"".join(parts)))
        self.assertEqual(img.size, (len(cases), 6))
        for x, (_, _, _, expected) in enumerate(cases):
            self.assertEqual(img.getpixel((x, 0)), expected)

    def test_repeat_introducer(self) -> None:
        # 3 red columns, 2 transparent columns, 1 green (! default), 1 green (!0 default)
        payload = b"#1;2;100;0;0!3~#2;2;0;100;0!2?!~!0~"
        img = _open_png(sixel.decode(payload))
        self.assertEqual(img.size, (7, 6))
        for x in range(3):
            for y in range(6):
                self.assertEqual(img.getpixel((x, y)), (255, 0, 0, 255))
        for x in range(3, 5):
            for y in range(6):
                self.assertEqual(img.getpixel((x, y)), (0, 0, 0, 0))
        for x in range(5, 7):
            for y in range(6):
                self.assertEqual(img.getpixel((x, y)), (0, 255, 0, 255))

    def test_carriage_return_layering_and_overwrite(self) -> None:
        # Band 0:
        # Pass 1 (red): '@' (bit 0) and 'A' (bit 1)
        # Pass 2 (green): 'A' (bit 1) at col 0, '?' (none) at col 1
        # Pass 3 (blue): '@' (bit 0) at col 0 -> overwrites red at (0, 0)
        payload = (
            b"#1;2;100;0;0@A$"
            b"#2;2;0;100;0A?$"
            b"#3;2;0;0;100@"
        )
        img = _open_png(sixel.decode(payload))
        self.assertEqual(img.size, (2, 6))
        self.assertEqual(img.getpixel((0, 0)), (0, 0, 255, 255))  # blue overwrote red
        self.assertEqual(img.getpixel((0, 1)), (0, 255, 0, 255))  # green preserved
        self.assertEqual(img.getpixel((1, 0)), (0, 0, 0, 0))      # transparent
        self.assertEqual(img.getpixel((1, 1)), (255, 0, 0, 255))  # red preserved
        self.assertEqual(img.getpixel((0, 2)), (0, 0, 0, 0))

    def test_newline_bands_and_trailing_newline(self) -> None:
        payload = b"#1;2;100;0;0~-#2;2;0;100;0~-"
        img = _open_png(sixel.decode(payload))
        self.assertEqual(img.size, (1, 12))
        for y in range(6):
            self.assertEqual(img.getpixel((0, y)), (255, 0, 0, 255))
        for y in range(6, 12):
            self.assertEqual(img.getpixel((0, y)), (0, 255, 0, 255))

    def test_raster_attributes_exact_height_and_padding(self) -> None:
        # 5x8 image: band 0 full (rows 0..5), band 1 bits 0..1 ('B' = 63+3 = 66 -> rows 6..7)
        payload = b'"1;1;5;8#1;2;100;100;0!3~-!3B'
        img = _open_png(sixel.decode(payload))
        self.assertEqual(img.size, (5, 8))
        self.assertEqual(img.getpixel((0, 0)), (255, 255, 0, 255))
        self.assertEqual(img.getpixel((2, 7)), (255, 255, 0, 255))
        self.assertEqual(img.getpixel((3, 0)), (0, 0, 0, 0))
        self.assertEqual(img.getpixel((4, 7)), (0, 0, 0, 0))

    def test_raster_only_transparent_canvas(self) -> None:
        img = _open_png(sixel.decode(b'"1;1;4;7'))
        self.assertEqual(img.size, (4, 7))
        for y in range(7):
            for x in range(4):
                self.assertEqual(img.getpixel((x, y)), (0, 0, 0, 0))

    def test_empty_and_whitespace(self) -> None:
        img = _open_png(sixel.decode(b""))
        self.assertEqual(img.size, (1, 1))
        self.assertEqual(img.getpixel((0, 0)), (0, 0, 0, 0))

        img2 = _open_png(sixel.decode(b"\r\n #1;2;0;100;0 \n ~ \r\n"))
        self.assertEqual(img2.size, (1, 6))
        self.assertEqual(img2.getpixel((0, 0)), (0, 255, 0, 255))

    def test_max_2048x2048_succeeds(self) -> None:
        # 341 full bands (2046 rows) + 1 band with bits 0..1 ('B', rows 2046..2047) = 2048 rows
        payload = b'"1;1;2048;2048#1;2;0;0;100' + (b"!2048~-" * 341) + b"!2048B-"
        img = _open_png(sixel.decode(payload))
        self.assertEqual(img.size, (2048, 2048))
        self.assertEqual(img.getpixel((0, 0)), (0, 0, 255, 255))
        self.assertEqual(img.getpixel((2047, 2047)), (0, 0, 255, 255))

    def test_reject_oversized_width(self) -> None:
        with self.assertRaises(ValueError):
            sixel.decode(b"!2049~")
        with self.assertRaises(ValueError):
            sixel.decode(b"!2049?")
        with self.assertRaises(ValueError):
            sixel.decode(b"~" * 2049)
        with self.assertRaises(ValueError):
            sixel.decode(b'"1;1;2049;10#1~')
        with self.assertRaises(ValueError):
            sixel.decode(b"!99999999999999999999~")

    def test_reject_oversized_height(self) -> None:
        with self.assertRaises(ValueError):
            sixel.decode(b'"1;1;10;2049#1~')
        # Band 341 (y=2046) with bit 2 set ('C' = 63+4 = 67 -> row 2048) exceeds 2048
        with self.assertRaises(ValueError):
            sixel.decode((b"-" * 341) + b"C")
        # Band 342 (y=2052) exceeds 2048
        with self.assertRaises(ValueError):
            sixel.decode((b"-" * 342) + b"@")
        # Excessive newlines alone
        with self.assertRaises(ValueError):
            sixel.decode(b"-" * 400)

    def test_pixel_draw_limit_8m(self) -> None:
        # 2048 * 6 = 12,288 pixel draws per pass
        # 651 passes = 7,999,488 <= 8,000,000 -> allowed
        ok_payload = b"#1;2;100;0;0" + (b"!2048~$" * 651)
        img = _open_png(sixel.decode(ok_payload))
        self.assertEqual(img.size, (2048, 6))

        # 652 passes = 8,011,776 > 8,000,000 -> rejected
        bad_payload = b"#1;2;100;0;0" + (b"!2048~$" * 652)
        with self.assertRaises(ValueError):
            sixel.decode(bad_payload)

    def test_type_error_on_non_bytes(self) -> None:
        with self.assertRaises(TypeError):
            sixel.decode("#1~")  # type: ignore[arg-type]

    def test_pillow_imported_lazily_inside_decode(self) -> None:
        # Verify importing sixel fresh does not import PIL
        saved_modules = {k: v for k, v in sys.modules.items() if k == "PIL" or k.startswith("PIL.") or k == "sixel"}
        try:
            for k in list(saved_modules):
                del sys.modules[k]
            import sixel as fresh_sixel  # noqa: F401
            self.assertNotIn("PIL", sys.modules)
        finally:
            for k in list(sys.modules):
                if k == "PIL" or k.startswith("PIL.") or k == "sixel":
                    del sys.modules[k]
            sys.modules.update(saved_modules)


if __name__ == "__main__":
    unittest.main()
