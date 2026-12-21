"""Render tmux capture-pane (-e -p) ANSI output to safe Qt RichText HTML."""

from __future__ import annotations

from functools import lru_cache
import html
import unicodedata

DEFAULT_FG = "#edeae5"
DEFAULT_BG = "#151618"
CURSOR_BG = "#f58220"
CURSOR_FG = "#151618"

# Custom dark-theme 16-color ANSI palette (0-7 standard, 8-15 bright).
PALETTE_16: tuple[str, ...] = (
    "#2a2c30",  # 0: black
    "#e06c75",  # 1: red
    "#98c379",  # 2: green
    "#e5c07b",  # 3: yellow
    "#61afef",  # 4: blue
    "#c678dd",  # 5: magenta
    "#56b6c2",  # 6: cyan
    "#d8d5cf",  # 7: white
    "#636871",  # 8: bright black
    "#f07c86",  # 9: bright red
    "#aed88f",  # 10: bright green
    "#f2cf8d",  # 11: bright yellow
    "#7bc0ff",  # 12: bright blue
    "#d891ef",  # 13: bright magenta
    "#6ecbd6",  # 14: bright cyan
    "#f7f5f0",  # 15: bright white
)

# Safety bounds to keep rendering lightweight and resistant to hostile input.
MAX_LINES = 2000
MAX_COLS = 1024
MAX_LINE_CHARS = 32768
MAX_ESC_LEN = 256
MAX_SGR_PARAMS = 32
MAX_CLUSTER_CHARS = 32

_PRE_OPEN = (
    '<pre style="'
    "margin:0;padding:0;white-space:pre;"
    f"color:{DEFAULT_FG};background-color:{DEFAULT_BG};"
    '">'
)
_PRE_CLOSE = "</pre>"

_StyleKey = tuple[str, str, bool, bool, bool, bool]
_DEFAULT_STYLE: _StyleKey = (DEFAULT_FG, DEFAULT_BG, False, False, False, False)


def _build_palette_256() -> tuple[str, ...]:
    colors = list(PALETTE_16)
    levels = (0, 95, 135, 175, 215, 255)
    for r in levels:
        for g in levels:
            for b in levels:
                colors.append(f"#{r:02x}{g:02x}{b:02x}")
    for i in range(24):
        v = 8 + i * 10
        colors.append(f"#{v:02x}{v:02x}{v:02x}")
    return tuple(colors)


PALETTE_256: tuple[str, ...] = _build_palette_256()


class _SgrState:
    __slots__ = ("fg", "bg", "bold", "dim", "italic", "underline", "inverse", "strike")

    def __init__(self) -> None:
        self.fg: str | None = None
        self.bg: str | None = None
        self.bold: bool = False
        self.dim: bool = False
        self.italic: bool = False
        self.underline: bool = False
        self.inverse: bool = False
        self.strike: bool = False

    def reset(self) -> None:
        self.fg = None
        self.bg = None
        self.bold = False
        self.dim = False
        self.italic = False
        self.underline = False
        self.inverse = False
        self.strike = False

    def style_key(self) -> _StyleKey:
        fg = self.fg if self.fg is not None else DEFAULT_FG
        bg = self.bg if self.bg is not None else DEFAULT_BG
        if self.inverse:
            fg, bg = bg, fg
        if self.dim:
            fg = _blend_hex(fg, bg)
        return (fg, bg, self.bold, self.italic, self.underline, self.strike)


@lru_cache(maxsize=256)
def _blend_hex(fg_hex: str, bg_hex: str) -> str:
    fr = int(fg_hex[1:3], 16)
    fg = int(fg_hex[3:5], 16)
    fb = int(fg_hex[5:7], 16)
    br = int(bg_hex[1:3], 16)
    bg = int(bg_hex[3:5], 16)
    bb = int(bg_hex[5:7], 16)
    r = (fr * 6 + br * 4) // 10
    g = (fg * 6 + bg * 4) // 10
    b = (fb * 6 + bb * 4) // 10
    return f"#{r:02x}{g:02x}{b:02x}"


@lru_cache(maxsize=512)
def _style_css(style: _StyleKey) -> str:
    if style == _DEFAULT_STYLE:
        return ""
    fg, bg, bold, italic, underline, strike = style
    parts: list[str] = []
    if fg != DEFAULT_FG:
        parts.append(f"color:{fg}")
    if bg != DEFAULT_BG:
        parts.append(f"background-color:{bg}")
    if bold:
        parts.append("font-weight:bold")
    if italic:
        parts.append("font-style:italic")
    if underline:
        parts.append("text-decoration:underline")
    elif strike:
        parts.append("text-decoration:line-through")
    return ";".join(parts) + ";" if parts else ""


def _parse_int(token: str) -> int | None:
    if not token:
        return 0
    if not token.isascii() or not token.isdigit():
        return None
    if len(token) > 5:
        return None
    return int(token)


def _clamp_u8(v: int) -> int:
    if v < 0:
        return 0
    if v > 255:
        return 255
    return v


def _parse_colon_color(parts: list[str]) -> str | None:
    if len(parts) < 3:
        return None
    mode = _parse_int(parts[1])
    if mode == 5:
        idx = _parse_int(parts[2])
        if idx is not None and 0 <= idx <= 255:
            return PALETTE_256[idx]
        return None
    if mode == 2:
        if len(parts) >= 6:
            r = _parse_int(parts[3])
            g = _parse_int(parts[4])
            b = _parse_int(parts[5])
        elif len(parts) == 5:
            r = _parse_int(parts[2])
            g = _parse_int(parts[3])
            b = _parse_int(parts[4])
        else:
            return None
        if r is not None and g is not None and b is not None:
            return f"#{_clamp_u8(r):02x}{_clamp_u8(g):02x}{_clamp_u8(b):02x}"
    return None


def _apply_sgr(state: _SgrState, params: str) -> None:
    if not params:
        state.reset()
        return

    tokens = params.split(";")
    if len(tokens) > MAX_SGR_PARAMS:
        tokens = tokens[:MAX_SGR_PARAMS]

    i = 0
    count = len(tokens)
    while i < count:
        tok = tokens[i]
        if ":" in tok:
            sub = tok.split(":")
            head = _parse_int(sub[0])
            if head == 4:
                submode = _parse_int(sub[1]) if len(sub) > 1 else 1
                state.underline = submode is not None and submode != 0
            elif head == 38:
                color = _parse_colon_color(sub)
                if color is not None:
                    state.fg = color
            elif head == 48:
                color = _parse_colon_color(sub)
                if color is not None:
                    state.bg = color
            # head == 58 (underline color) or unknown colon subparams ignored safely
            i += 1
            continue

        code = _parse_int(tok)
        if code is None:
            i += 1
            continue

        if code == 0:
            state.reset()
        elif code == 1:
            state.bold = True
        elif code == 2:
            state.dim = True
        elif code == 3:
            state.italic = True
        elif code == 4:
            state.underline = True
        elif code == 7:
            state.inverse = True
        elif code == 9:
            state.strike = True
        elif code == 22:
            state.bold = False
            state.dim = False
        elif code == 23:
            state.italic = False
        elif code == 24:
            state.underline = False
        elif code == 27:
            state.inverse = False
        elif code == 29:
            state.strike = False
        elif 30 <= code <= 37:
            state.fg = PALETTE_16[code - 30]
        elif code == 39:
            state.fg = None
        elif 40 <= code <= 47:
            state.bg = PALETTE_16[code - 40]
        elif code == 49:
            state.bg = None
        elif 90 <= code <= 97:
            state.fg = PALETTE_16[code - 90 + 8]
        elif 100 <= code <= 107:
            state.bg = PALETTE_16[code - 100 + 8]
        elif code in (38, 48, 58):
            if i + 1 >= count:
                break
            mode = _parse_int(tokens[i + 1])
            if mode == 5:
                if i + 2 >= count:
                    break
                idx = _parse_int(tokens[i + 2])
                if idx is not None and 0 <= idx <= 255:
                    if code == 38:
                        state.fg = PALETTE_256[idx]
                    elif code == 48:
                        state.bg = PALETTE_256[idx]
                i += 3
                continue
            if mode == 2:
                if i + 4 >= count:
                    break
                r = _parse_int(tokens[i + 2])
                g = _parse_int(tokens[i + 3])
                b = _parse_int(tokens[i + 4])
                if r is not None and g is not None and b is not None:
                    color = f"#{_clamp_u8(r):02x}{_clamp_u8(g):02x}{_clamp_u8(b):02x}"
                    if code == 38:
                        state.fg = color
                    elif code == 48:
                        state.bg = color
                i += 5
                continue
        i += 1


def _skip_string_seq(line: str, start: int) -> int:
    """Skip OSC/DCS/SOS/PM/APC payload until BEL, ST (ESC \\ or 0x9c), or EOL."""
    n = len(line)
    j = start
    while j < n:
        ch = line[j]
        if ch == "\x07" or ch == "\x9c":
            return j + 1
        if ch == "\x1b":
            if j + 1 < n and line[j + 1] == "\\":
                return j + 2
            return j
        j += 1
    return n


def _skip_csi(line: str, start: int, state: _SgrState) -> int:
    """Parse or strip a CSI sequence starting just after ESC [ or 0x9b."""
    n = len(line)
    j = start
    has_private = False
    while j < n:
        cp = ord(line[j])
        if 0x30 <= cp <= 0x3F:
            if cp >= 0x3C:  # '<', '=', '>', '?'
                has_private = True
            j += 1
        else:
            break
    param_end = j
    while j < n and 0x20 <= ord(line[j]) <= 0x2F:
        j += 1
    inter_end = j
    if j < n and 0x40 <= ord(line[j]) <= 0x7E:
        if line[j] == "m" and inter_end == param_end and not has_private:
            if param_end - start <= MAX_ESC_LEN:
                _apply_sgr(state, line[start:param_end])
        return j + 1
    return j


def _char_info(ch: str) -> tuple[bool, int]:
    """Return (keep, display_width) for a non-ASCII character."""
    cp = ord(ch)
    if ch in ("\u200b", "\u200c", "\u200d"):
        return True, 0
    cat = unicodedata.category(ch)
    if cat in ("Cc", "Cf", "Cs", "Zl", "Zp"):
        return False, 0
    if cat in ("Mn", "Me") or unicodedata.combining(ch) != 0 or 0x1160 <= cp <= 0x11FF:
        return True, 0
    if unicodedata.east_asian_width(ch) in ("W", "F"):
        return True, 2
    return True, 1


def _cursor_style(base: _StyleKey) -> _StyleKey:
    _, _, bold, italic, underline, strike = base
    return (CURSOR_FG, CURSOR_BG, bold, italic, underline, strike)


def _render_line(line: str, state: _SgrState, cursor_col: int) -> str:
    if len(line) > MAX_LINE_CHARS:
        line = line[:MAX_LINE_CHARS]

    # Each cell: [text, start_col, width, style_key]
    cells: list[list[object]] = []
    col = 0
    truncated = False
    prev_was_zwj = False
    cur_style = state.style_key()

    i = 0
    n = len(line)
    while i < n:
        ch = line[i]
        cp = ord(ch)

        if 0x20 <= cp <= 0x7E:
            prev_was_zwj = False
            if not truncated and col < MAX_COLS:
                cells.append([ch, col, 1, cur_style])
                col += 1
            else:
                truncated = True
            i += 1
            continue

        if cp == 0x1B:
            if i + 1 >= n:
                break
            nxt = line[i + 1]
            if nxt == "[":
                i = _skip_csi(line, i + 2, state)
                cur_style = state.style_key()
            elif nxt in ("]", "P", "X", "^", "_"):
                i = _skip_string_seq(line, i + 2)
            else:
                j = i + 1
                while j < n and 0x20 <= ord(line[j]) <= 0x2F:
                    j += 1
                if j < n and 0x30 <= ord(line[j]) <= 0x7E:
                    j += 1
                i = j if j > i + 1 else i + 1
            continue

        if cp < 0x20 or 0x7F <= cp <= 0x9F:
            if cp == 0x9B:
                i = _skip_csi(line, i + 1, state)
                cur_style = state.style_key()
            elif cp in (0x90, 0x98, 0x9D, 0x9E, 0x9F):
                i = _skip_string_seq(line, i + 1)
            else:
                i += 1
            continue

        keep, width = _char_info(ch)
        i += 1
        if not keep or truncated:
            continue

        if width == 0:
            if cells:
                prev_text: str = cells[-1][0]  # type: ignore[assignment]
                if len(prev_text) < MAX_CLUSTER_CHARS:
                    cells[-1][0] = prev_text + ch
                    if ch == "\u200d":
                        prev_was_zwj = True
            elif col < MAX_COLS:
                cells.append([ch, col, 0, cur_style])
                if ch == "\u200d":
                    prev_was_zwj = True
            continue

        if prev_was_zwj and cells and cp >= 0x2000:
            prev_text = cells[-1][0]  # type: ignore[assignment]
            if len(prev_text) < MAX_CLUSTER_CHARS:
                cells[-1][0] = prev_text + ch
                prev_was_zwj = False
                continue

        prev_was_zwj = False
        if col + width <= MAX_COLS:
            cells.append([ch, col, width, cur_style])
            col += width
        else:
            truncated = True

    has_cursor = 0 <= cursor_col < MAX_COLS
    if has_cursor:
        placed = False
        for cell in cells:
            c_start: int = cell[1]  # type: ignore[assignment]
            c_width: int = cell[2]  # type: ignore[assignment]
            if c_width > 0 and c_start <= cursor_col < c_start + c_width:
                if cell[0] == " ":
                    cell[0] = "\u00a0"
                cell[3] = _cursor_style(cell[3])  # type: ignore[arg-type]
                placed = True
                break
        if not placed:
            pad = cursor_col - col
            if pad > 0:
                cells.append([" " * pad, col, pad, _DEFAULT_STYLE])
                col += pad
            # QTextDocument drops backgrounds on trailing ordinary spaces.
            cells.append(["\u00a0", col, 1, _cursor_style(_DEFAULT_STYLE)])
            col += 1

    if not cells:
        return " "

    out: list[str] = []
    run_style: _StyleKey = cells[0][3]  # type: ignore[assignment]
    run_parts: list[str] = [cells[0][0]]  # type: ignore[list-item]

    for cell in cells[1:]:
        cell_style: _StyleKey = cell[3]  # type: ignore[assignment]
        cell_text: str = cell[0]  # type: ignore[assignment]
        if cell_style == run_style:
            run_parts.append(cell_text)
        else:
            escaped = html.escape("".join(run_parts), quote=True)
            css = _style_css(run_style)
            out.append(f'<span style="{css}">{escaped}</span>' if css else escaped)
            run_style = cell_style
            run_parts = [cell_text]

    escaped = html.escape("".join(run_parts), quote=True)
    css = _style_css(run_style)
    out.append(f'<span style="{css}">{escaped}</span>' if css else escaped)
    return "".join(out)


def render(lines: list[str], cursor_x: int = -1, cursor_y: int = -1) -> str:
    """Render tmux capture-pane -e -p lines into safe Qt TextEdit.RichText HTML.

    Args:
        lines: Captured terminal lines (SGR attributes may span across lines).
        cursor_x: 0-based cursor column, or negative to hide cursor.
        cursor_y: 0-based cursor row, or negative to hide cursor.

    Returns:
        Monospace HTML string suitable for Qt TextEdit.RichText.
    """
    if not lines:
        return f"{_PRE_OPEN}{_PRE_CLOSE}"

    bounded_lines = lines[:MAX_LINES]
    show_cursor = cursor_x >= 0 and cursor_y >= 0
    state = _SgrState()
    rendered_rows: list[str] = []

    for row_idx, line in enumerate(bounded_lines):
        row_cursor_x = cursor_x if (show_cursor and row_idx == cursor_y) else -1
        rendered_rows.append(_render_line(line, state, row_cursor_x))

    return f"{_PRE_OPEN}{'<br>'.join(rendered_rows)}{_PRE_CLOSE}"
