"""Unit tests for ansi.render."""

from __future__ import annotations

from html.parser import HTMLParser
import time
import unittest

import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "dots/.config/quickshell/flash-impulse/scripts/desktop/terminal"))
from ansi import (
    CURSOR_BG,
    CURSOR_FG,
    DEFAULT_BG,
    DEFAULT_FG,
    MAX_CLUSTER_CHARS,
    MAX_COLS,
    MAX_LINES,
    PALETTE_16,
    PALETTE_256,
    render,
)


class _StrictQtHtmlValidator(HTMLParser):
    """Validates rendered HTML uses only safe Qt RichText tags/attrs and captures structure."""

    ALLOWED_TAGS = {"pre", "span", "br"}

    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.stack: list[str] = []
        self.tags: list[tuple[str, dict[str, str | None]]] = []
        self.rows: list[list[tuple[str, str]]] = [[]]  # list of rows; each row has (style, text)
        self._cur_span_style: str = ""

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        if tag not in self.ALLOWED_TAGS:
            raise AssertionError(f"Disallowed tag: {tag!r}")
        attr_map = dict(attrs)
        for k in attr_map:
            if k != "style":
                raise AssertionError(f"Disallowed attribute {k!r} on <{tag}>")
        self.tags.append((tag, attr_map))
        if tag == "br":
            self.rows.append([])
        else:
            self.stack.append(tag)
            if tag == "span":
                self._cur_span_style = attr_map.get("style") or ""

    def handle_endtag(self, tag: str) -> None:
        if not self.stack or self.stack[-1] != tag:
            raise AssertionError(f"Mismatched closing tag </{tag}>; stack={self.stack}")
        self.stack.pop()
        if tag == "span":
            self._cur_span_style = ""

    def handle_data(self, data: str) -> None:
        self.rows[-1].append((self._cur_span_style, data))

    def finish(self) -> None:
        self.close()
        if self.stack:
            raise AssertionError(f"Unclosed tags: {self.stack}")


def _parse_html(doc: str) -> _StrictQtHtmlValidator:
    parser = _StrictQtHtmlValidator()
    parser.feed(doc)
    parser.finish()
    return parser


class TestBasicLayoutAndTheme(unittest.TestCase):
    def test_wrapper_style_and_theme(self) -> None:
        out = render(["hello"], -1, -1)
        self.assertNotIn("\n", out)
        self.assertTrue(out.startswith("<pre style=\""))
        self.assertTrue(out.endswith("</pre>"))
        parsed = _parse_html(out)
        self.assertEqual(parsed.tags[0][0], "pre")
        pre_style = parsed.tags[0][1]["style"] or ""
        self.assertIn("margin:0", pre_style)
        self.assertIn("white-space:pre", pre_style)
        self.assertIn(f"color:{DEFAULT_FG}", pre_style)
        self.assertIn(f"background-color:{DEFAULT_BG}", pre_style)
        self.assertEqual(DEFAULT_FG, "#edeae5")
        self.assertEqual(DEFAULT_BG, "#151618")

    def test_empty_input_and_row_count_preservation(self) -> None:
        empty = render([], -1, -1)
        parsed_empty = _parse_html(empty)
        self.assertEqual(empty.count("<br>"), 0)
        self.assertEqual(parsed_empty.rows, [[]])

        one_blank = render([""], -1, -1)
        parsed_one = _parse_html(one_blank)
        self.assertEqual(one_blank.count("<br>"), 0)
        self.assertEqual(parsed_one.rows, [[("", " ")]])

        blanks = render(["first", "", "third", ""], -1, -1)
        self.assertEqual(blanks.count("<br>"), 3)
        parsed = _parse_html(blanks)
        self.assertEqual(len(parsed.rows), 4)
        self.assertEqual("".join(t for _, t in parsed.rows[0]), "first")
        self.assertEqual("".join(t for _, t in parsed.rows[1]), " ")
        self.assertEqual("".join(t for _, t in parsed.rows[2]), "third")
        self.assertEqual("".join(t for _, t in parsed.rows[3]), " ")

    def test_preserves_spaces(self) -> None:
        out = render(["  a   b  ", "   "], -1, -1)
        parsed = _parse_html(out)
        self.assertEqual("".join(t for _, t in parsed.rows[0]), "  a   b  ")
        self.assertEqual("".join(t for _, t in parsed.rows[1]), "   ")

    def test_default_style_has_no_unnecessary_span(self) -> None:
        out = render(["plain text"], -1, -1)
        self.assertNotIn("<span", out)


class TestSgrColorsAndAttributes(unittest.TestCase):
    def test_16_colors_fg_and_bg(self) -> None:
        for idx in range(8):
            fg_code = 30 + idx
            bg_code = 40 + idx
            out = render([f"\x1b[{fg_code};{bg_code}mX\x1b[0m"], -1, -1)
            parsed = _parse_html(out)
            style, text = parsed.rows[0][0]
            self.assertEqual(text, "X")
            self.assertIn(f"color:{PALETTE_16[idx]}", style)
            self.assertIn(f"background-color:{PALETTE_16[idx]}", style)

        for idx in range(8):
            fg_code = 90 + idx
            bg_code = 100 + idx
            out = render([f"\x1b[{fg_code};{bg_code}mY\x1b[39;49mZ"], -1, -1)
            parsed = _parse_html(out)
            style_y, text_y = parsed.rows[0][0]
            style_z, text_z = parsed.rows[0][1]
            self.assertEqual(text_y, "Y")
            self.assertIn(f"color:{PALETTE_16[idx + 8]}", style_y)
            self.assertIn(f"background-color:{PALETTE_16[idx + 8]}", style_y)
            self.assertEqual((style_z, text_z), ("", "Z"))

    def test_256_colors_semicolon_and_colon(self) -> None:
        # 16 = #000000, 196 = #ff0000, 232 = #080808, 255 = #eeeeee
        self.assertEqual(PALETTE_256[16], "#000000")
        self.assertEqual(PALETTE_256[196], "#ff0000")
        self.assertEqual(PALETTE_256[232], "#080808")
        self.assertEqual(PALETTE_256[255], "#eeeeee")

        out = render(["\x1b[38;5;196;48;5;232mA\x1b[38:5:46;48:5:255mB"], -1, -1)
        parsed = _parse_html(out)
        s_a, t_a = parsed.rows[0][0]
        s_b, t_b = parsed.rows[0][1]
        self.assertEqual(t_a, "A")
        self.assertIn("color:#ff0000", s_a)
        self.assertIn("background-color:#080808", s_a)
        self.assertEqual(t_b, "B")
        self.assertIn(f"color:{PALETTE_256[46]}", s_b)
        self.assertIn("background-color:#eeeeee", s_b)

    def test_truecolor_semicolon_and_colon_and_clamping(self) -> None:
        out = render(
            [
                "\x1b[38;2;18;52;86;48;2;255;0;128mT1"
                "\x1b[38:2::1:2:3;48:2:10:20:300mT2"
                "\x1b[38:2:0:100:150:200mT3"
            ],
            -1,
            -1,
        )
        parsed = _parse_html(out)
        s1, t1 = parsed.rows[0][0]
        s2, t2 = parsed.rows[0][1]
        s3, t3 = parsed.rows[0][2]
        self.assertEqual(t1, "T1")
        self.assertIn("color:#123456", s1)
        self.assertIn("background-color:#ff0080", s1)
        self.assertEqual(t2, "T2")
        self.assertIn("color:#010203", s2)
        self.assertIn("background-color:#0a14ff", s2)
        self.assertEqual(t3, "T3")
        self.assertIn("color:#6496c8", s3)

    def test_bold_italic_underline_and_reset_variants(self) -> None:
        out = render(
            [
                "\x1b[1;3;4mALL\x1b[22mNO_B\x1b[23mNO_I\x1b[24mPLAIN"
                "\x1b[4:3mCURLY\x1b[4:0mOFF\x1b[1;31mRED\x1b[mRESET"
            ],
            -1,
            -1,
        )
        parsed = _parse_html(out)
        runs = parsed.rows[0]
        self.assertEqual(runs[0][1], "ALL")
        self.assertIn("font-weight:bold", runs[0][0])
        self.assertIn("font-style:italic", runs[0][0])
        self.assertIn("text-decoration:underline", runs[0][0])

        self.assertEqual(runs[1][1], "NO_B")
        self.assertNotIn("font-weight:bold", runs[1][0])
        self.assertIn("font-style:italic", runs[1][0])
        self.assertIn("text-decoration:underline", runs[1][0])

        self.assertEqual(runs[2][1], "NO_I")
        self.assertNotIn("font-style:italic", runs[2][0])
        self.assertIn("text-decoration:underline", runs[2][0])

        self.assertEqual(runs[3], ("", "PLAIN"))
        self.assertEqual(runs[4][1], "CURLY")
        self.assertIn("text-decoration:underline", runs[4][0])
        self.assertEqual(runs[5], ("", "OFF"))
        self.assertEqual(runs[6][1], "RED")
        self.assertIn("font-weight:bold", runs[6][0])
        self.assertIn(f"color:{PALETTE_16[1]}", runs[6][0])
        self.assertEqual(runs[7], ("", "RESET"))

    def test_inverse_default_and_colored(self) -> None:
        out = render(
            ["\x1b[7mDEF\x1b[31mFG\x1b[42mBOTH\x1b[27mNORM\x1b[0m"],
            -1,
            -1,
        )
        parsed = _parse_html(out)
        runs = parsed.rows[0]
        # Default inverse: fg=#151618, bg=#edeae5
        self.assertEqual(runs[0][1], "DEF")
        self.assertIn(f"color:{DEFAULT_BG}", runs[0][0])
        self.assertIn(f"background-color:{DEFAULT_FG}", runs[0][0])
        # Red fg + default bg inverted: fg=#151618, bg=red
        self.assertEqual(runs[1][1], "FG")
        self.assertIn(f"color:{DEFAULT_BG}", runs[1][0])
        self.assertIn(f"background-color:{PALETTE_16[1]}", runs[1][0])
        # Red fg + green bg inverted: fg=green, bg=red
        self.assertEqual(runs[2][1], "BOTH")
        self.assertIn(f"color:{PALETTE_16[2]}", runs[2][0])
        self.assertIn(f"background-color:{PALETTE_16[1]}", runs[2][0])
        # Inverse off: fg=red, bg=green
        self.assertEqual(runs[3][1], "NORM")
        self.assertIn(f"color:{PALETTE_16[1]}", runs[3][0])
        self.assertIn(f"background-color:{PALETTE_16[2]}", runs[3][0])

    def test_sgr_spans_across_lines(self) -> None:
        out = render(
            ["\x1b[32;1mline1", "", "line3\x1b[0m", "line4"],
            -1,
            -1,
        )
        parsed = _parse_html(out)
        self.assertEqual(len(parsed.rows), 4)
        self.assertIn(f"color:{PALETTE_16[2]}", parsed.rows[0][0][0])
        self.assertIn("font-weight:bold", parsed.rows[0][0][0])
        self.assertEqual(parsed.rows[1], [("", " ")])
        self.assertIn(f"color:{PALETTE_16[2]}", parsed.rows[2][0][0])
        self.assertIn("font-weight:bold", parsed.rows[2][0][0])
        self.assertEqual(parsed.rows[3], [("", "line4")])

    def test_span_merging_efficiency(self) -> None:
        out = render(["\x1b[34mhello world\x1b[0m"], -1, -1)
        self.assertEqual(out.count("<span"), 1)
        self.assertEqual(out.count("</span>"), 1)

    def test_underline_color_58_does_not_corrupt_state(self) -> None:
        out = render(["\x1b[4;58;2;255;0;0mU\x1b[59mV"], -1, -1)
        parsed = _parse_html(out)
        self.assertEqual(len(parsed.rows[0]), 1)
        self.assertEqual(parsed.rows[0][0][1], "UV")
        self.assertIn("text-decoration:underline", parsed.rows[0][0][0])


class TestOrangeBlockCursor(unittest.TestCase):
    def test_cursor_color_is_orange(self) -> None:
        self.assertRegex(CURSOR_BG, r"^#[0-9a-f]{6}$")
        r = int(CURSOR_BG[1:3], 16)
        g = int(CURSOR_BG[3:5], 16)
        b = int(CURSOR_BG[5:7], 16)
        self.assertGreaterEqual(r, 220)
        self.assertTrue(100 <= g <= 170)
        self.assertLessEqual(b, 70)

    def test_cursor_hidden_when_negative_or_out_of_row_bounds(self) -> None:
        for cx, cy in [(-1, -1), (-1, 0), (0, -1), (0, 2), (5, 10)]:
            out = render(["abc", "def"], cx, cy)
            self.assertNotIn(CURSOR_BG, out)
            self.assertEqual(out.count("<br>"), 1)

    def test_cursor_on_character_and_attributes_preserved(self) -> None:
        out = render(["\x1b[1;3;4mabc"], 1, 0)
        parsed = _parse_html(out)
        runs = parsed.rows[0]
        self.assertEqual([t for _, t in runs], ["a", "b", "c"])
        self.assertNotIn(CURSOR_BG, runs[0][0])
        self.assertIn(f"background-color:{CURSOR_BG}", runs[1][0])
        self.assertIn(f"color:{CURSOR_FG}", runs[1][0])
        self.assertIn("font-weight:bold", runs[1][0])
        self.assertIn("font-style:italic", runs[1][0])
        self.assertIn("text-decoration:underline", runs[1][0])
        self.assertNotIn(CURSOR_BG, runs[2][0])

    def test_cursor_past_eol_and_on_empty_line_pads_spaces(self) -> None:
        out = render(["hi", ""], 4, 0)
        parsed = _parse_html(out)
        self.assertEqual(parsed.rows[0][0], ("", "hi  "))
        self.assertEqual(parsed.rows[0][1][1], "\u00a0")
        self.assertIn(f"background-color:{CURSOR_BG}", parsed.rows[0][1][0])
        self.assertEqual(parsed.rows[1], [("", " ")])

        out2 = render(["hi", ""], 3, 1)
        parsed2 = _parse_html(out2)
        self.assertEqual(parsed2.rows[1][0], ("", "   "))
        self.assertEqual(parsed2.rows[1][1][1], "\u00a0")
        self.assertIn(f"background-color:{CURSOR_BG}", parsed2.rows[1][1][0])

        out3 = render([""], 0, 0)
        parsed3 = _parse_html(out3)
        self.assertEqual(len(parsed3.rows[0]), 1)
        self.assertEqual(parsed3.rows[0][0][1], "\u00a0")
        self.assertIn(f"background-color:{CURSOR_BG}", parsed3.rows[0][0][0])


class TestUnicodeWideAndCombining(unittest.TestCase):
    def test_wide_cjk_cursor_columns(self) -> None:
        # Columns: 'A'=0, '中'=1..2, 'B'=3
        for cx, expected_cursor_text in [(0, "A"), (1, "中"), (2, "中"), (3, "B")]:
            out = render(["A中B"], cx, 0)
            parsed = _parse_html(out)
            cursor_runs = [t for s, t in parsed.rows[0] if CURSOR_BG in s]
            self.assertEqual(cursor_runs, [expected_cursor_text], f"cursor_x={cx}")

        # Cursor right after 'B' (col 4) -> no extra padding before cursor space
        out_after = render(["A中B"], 4, 0)
        parsed_after = _parse_html(out_after)
        self.assertEqual(parsed_after.rows[0][0], ("", "A中B"))
        self.assertEqual(parsed_after.rows[0][1][1], "\u00a0")
        self.assertIn(CURSOR_BG, parsed_after.rows[0][1][0])

    def test_combining_marks_and_cursor_alignment(self) -> None:
        # 'e\u0301' occupies col 0 (width 1), 'x' occupies col 1 (width 1)
        out0 = render(["e\u0301x"], 0, 0)
        parsed0 = _parse_html(out0)
        self.assertEqual(parsed0.rows[0][0][1], "e\u0301")
        self.assertIn(CURSOR_BG, parsed0.rows[0][0][0])
        self.assertEqual(parsed0.rows[0][1], ("", "x"))

        out1 = render(["e\u0301x"], 1, 0)
        parsed1 = _parse_html(out1)
        self.assertEqual(parsed1.rows[0][0], ("", "e\u0301"))
        self.assertEqual(parsed1.rows[0][1][1], "x")
        self.assertIn(CURSOR_BG, parsed1.rows[0][1][0])

    def test_combining_mark_on_wide_char_and_sgr_boundary(self) -> None:
        out = render(["\x1b[31m中\x1b[32m\u0301a"], 2, 0)
        parsed = _parse_html(out)
        self.assertEqual(parsed.rows[0][0][1], "中\u0301")
        self.assertIn(f"color:{PALETTE_16[1]}", parsed.rows[0][0][0])
        self.assertEqual(parsed.rows[0][1][1], "a")
        self.assertIn(CURSOR_BG, parsed.rows[0][1][0])

    def test_zwj_emoji_cluster_kept_intact(self) -> None:
        family = "\U0001f468\u200d\U0001f469\u200d\U0001f467"
        out = render([f"{family}Z"], 0, 0)
        parsed = _parse_html(out)
        self.assertEqual(parsed.rows[0][0][1], family)
        self.assertIn(CURSOR_BG, parsed.rows[0][0][0])
        self.assertEqual(parsed.rows[0][1], ("", "Z"))

        out_z = render([f"{family}Z"], 2, 0)
        parsed_z = _parse_html(out_z)
        self.assertEqual(parsed_z.rows[0][0], ("", family))
        self.assertEqual(parsed_z.rows[0][1][1], "Z")
        self.assertIn(CURSOR_BG, parsed_z.rows[0][1][0])

    def test_orphan_leading_combining_mark(self) -> None:
        out = render(["\u0301a"], 0, 0)
        parsed = _parse_html(out)
        cursor_runs = [t for s, t in parsed.rows[0] if CURSOR_BG in s]
        self.assertEqual(cursor_runs, ["a"])


class TestSecurityAndControlCodeStripping(unittest.TestCase):
    def test_html_hostile_input_escaped(self) -> None:
        payload = '<script>alert("xss")</script><img src=x onerror=\'boom\'>&<b>no</b></span>'
        out = render([payload], 0, 0)
        parsed = _parse_html(out)
        self.assertNotIn("<script", out)
        self.assertNotIn("<img", out)
        self.assertNotIn("<b>", out)
        self.assertEqual("".join(t for _, t in parsed.rows[0]), payload)

    def test_strips_non_sgr_csi_osc_dcs_esc_and_controls(self) -> None:
        line = (
            "\x1b[2J\x1b[1;1H\x1b[?25l\x1b[>4;2m"
            "\x1b]0;<script>evil</script>\x07"
            "\x1b]8;;https://example.com/?a=<x>\x1b\\"
            "\x9d0;c1osc\x9c"
            "\x1bP+q544e\x1b\\"
            "\x1b_apc payload\x1b\\"
            "\x1b^pm payload\x1b\\"
            "\x1bXsos payload\x1b\\"
            "\x1b(B\x1b7\x1b8\x1b="
            "A\x00\x07\x08\t\n\r\x0b\x0c\x1f\x7f\x85\u2028\u2029\u202eB"
            "\x1b]0;unterminated<script>"
        )
        out = render([line], -1, -1)
        parsed = _parse_html(out)
        self.assertEqual("".join(t for _, t in parsed.rows[0]), "AB")
        self.assertNotIn("script", out)
        self.assertNotIn("evil", out)
        self.assertNotIn("payload", out)
        self.assertNotIn("\n", out)

    def test_malformed_and_truncated_sgr_sequences(self) -> None:
        cases = [
            "\x1b[38;5mA",
            "\x1b[38;2;1;2mB",
            "\x1b[38;5;999mC",
            "\x1b[38:2:1mD",
            "\x1b[999999999999999mE",
            "\x1b[123",
            "\x1b",
            "\x1b[123\x1b[31mF",
            "\x9b31mG",
        ]
        out = render(cases, -1, -1)
        parsed = _parse_html(out)
        self.assertEqual(len(parsed.rows), len(cases))
        self.assertEqual("".join(t for _, t in parsed.rows[0]), "A")
        self.assertEqual("".join(t for _, t in parsed.rows[1]), "B")
        self.assertEqual("".join(t for _, t in parsed.rows[2]), "C")
        self.assertEqual("".join(t for _, t in parsed.rows[3]), "D")
        self.assertEqual("".join(t for _, t in parsed.rows[4]), "E")
        self.assertEqual("".join(t for _, t in parsed.rows[5]), " ")
        self.assertEqual("".join(t for _, t in parsed.rows[6]), " ")
        self.assertEqual(parsed.rows[7][0][1], "F")
        self.assertIn(f"color:{PALETTE_16[1]}", parsed.rows[7][0][0])
        self.assertEqual(parsed.rows[8][0][1], "G")
        self.assertIn(f"color:{PALETTE_16[1]}", parsed.rows[8][0][0])


class TestBoundsAndPerformance(unittest.TestCase):
    def test_huge_cursor_x_bounded(self) -> None:
        out = render(["abc"], 10_000_000, 0)
        parsed = _parse_html(out)
        self.assertEqual("".join(t for _, t in parsed.rows[0]), "abc")
        self.assertNotIn(CURSOR_BG, out)

    def test_excessive_lines_cols_zalgo_and_sgr_bounded(self) -> None:
        # Line count bound
        many = render(["x"] * (MAX_LINES + 200), -1, -1)
        self.assertEqual(many.count("<br>"), MAX_LINES - 1)

        # Column bound
        long_line = "a" * (MAX_COLS + 5000) + "\x1b[31m"
        out_cols = render([long_line, "next"], -1, -1)
        parsed = _parse_html(out_cols)
        self.assertEqual(len("".join(t for _, t in parsed.rows[0])), MAX_COLS)
        # SGR at end of long line (within MAX_LINE_CHARS) still applied to next line
        self.assertIn(f"color:{PALETTE_16[1]}", parsed.rows[1][0][0])

        # Zalgo combining cluster bound
        zalgo = "a" + ("\u0301" * 5000) + "b"
        out_z = render([zalgo], -1, -1)
        parsed_z = _parse_html(out_z)
        rendered_text = "".join(t for _, t in parsed_z.rows[0])
        self.assertEqual(len(rendered_text), MAX_CLUSTER_CHARS + 1)
        self.assertTrue(rendered_text.startswith("a"))
        self.assertTrue(rendered_text.endswith("b"))

        # Giant SGR parameter list
        huge_sgr = "\x1b[" + ";".join(["1"] * 5000) + "mOK"
        out_sgr = render([huge_sgr], -1, -1)
        parsed_sgr = _parse_html(out_sgr)
        self.assertEqual("".join(t for _, t in parsed_sgr.rows[0]), "OK")

    def test_realistic_pane_performance(self) -> None:
        lines = [
            f"\x1b[38;5;{(i * 7) % 256}m{i:02d}\x1b[0m "
            f"\x1b[1;34muser@host\x1b[0m:\x1b[32m~/proj\x1b[0m$ "
            + ("status ok " * 12)
            for i in range(50)
        ]
        t0 = time.perf_counter()
        out = render(lines, 15, 25)
        elapsed = time.perf_counter() - t0
        self.assertEqual(out.count("<br>"), 49)
        self.assertIn(CURSOR_BG, out)
        self.assertLess(elapsed, 0.5)


if __name__ == "__main__":
    unittest.main()
