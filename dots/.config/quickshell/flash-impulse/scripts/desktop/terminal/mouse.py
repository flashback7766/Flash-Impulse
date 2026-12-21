"""Encode terminal mouse events for SGR (1006) and legacy X10 protocols."""

_ACTIVE_MODES = {1000, 1002, 1003}
_BUTTONS = {0, 1, 2, 3, 64, 65}
_WHEEL_BUTTONS = {64, 65}
_X10_MAX_COORD = 223


def encode(mode: int, sgr: bool, button: int, action: str,
           x: int, y: int, mods: int) -> bytes:
    """Return the terminal byte sequence for one mouse event, or b"".

    x and y are 1-based coordinates. ``mods`` already contains the xterm
    modifier bits (shift=4, meta=8, ctrl=16).
    """
    if mode not in _ACTIVE_MODES:
        return b""
    if action not in ("press", "release", "move"):
        return b""
    if button not in _BUTTONS:
        return b""
    if x < 1 or y < 1:
        return b""

    is_wheel = button in _WHEEL_BUTTONS
    if action == "press":
        if button == 3:
            return b""
    elif action == "release":
        if is_wheel:
            return b""
    else:  # move
        if mode == 1000 or is_wheel:
            return b""
        if mode == 1002 and button == 3:
            return b""

    code = button | mods
    if action == "move":
        code |= 32

    if sgr:
        final = "m" if action == "release" else "M"
        return f"\x1b[<{code};{x};{y}{final}".encode("ascii")

    if x > _X10_MAX_COORD or y > _X10_MAX_COORD:
        return b""
    if action == "release":
        # Legacy X10 cannot identify the released button.
        code = 3 | (mods & ~3)
    return b"\x1b[M" + bytes((code + 32, x + 32, y + 32))
