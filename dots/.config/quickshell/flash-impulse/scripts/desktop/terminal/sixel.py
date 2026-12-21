"""Pure-Python DEC Sixel DCS payload decoder returning PNG bytes."""

from __future__ import annotations

import colorsys
import io

MAX_WIDTH = 2048
MAX_HEIGHT = 2048
MAX_PIXEL_DRAWS = 8_000_000
MAX_PAYLOAD_BYTES = 32 * 1024 * 1024
MAX_PALETTE_SIZE = 65536
_PARAM_CAP = 10_000_000

_POPCOUNT = tuple(i.bit_count() for i in range(64))
_BIT_OFFSETS = tuple(tuple(b for b in range(6) if i & (1 << b)) for i in range(64))
_HIGHEST_BIT_PLUS_1 = tuple(i.bit_length() for i in range(64))

# Standard DEC VT340 16-color default palette (RGBA bytes).
_VT340_PALETTE: dict[int, bytes] = {
    0: bytes((0, 0, 0, 255)),
    1: bytes((51, 51, 204, 255)),
    2: bytes((204, 33, 33, 255)),
    3: bytes((51, 204, 51, 255)),
    4: bytes((204, 51, 204, 255)),
    5: bytes((51, 204, 204, 255)),
    6: bytes((204, 204, 51, 255)),
    7: bytes((135, 135, 135, 255)),
    8: bytes((66, 66, 66, 255)),
    9: bytes((84, 84, 153, 255)),
    10: bytes((153, 66, 66, 255)),
    11: bytes((84, 153, 84, 255)),
    12: bytes((153, 84, 153, 255)),
    13: bytes((84, 153, 153, 255)),
    14: bytes((153, 153, 84, 255)),
    15: bytes((204, 204, 204, 255)),
}
_DEFAULT_COLOR = _VT340_PALETTE[0]


def _parse_params(data: bytes, i: int, n: int, max_params: int = 8) -> tuple[list[int], int]:
    """Parse semicolon-separated unsigned integer parameters starting at index i."""
    params: list[int] = []
    if i >= n:
        return params, i

    b = data[i]
    if not (48 <= b <= 57 or b == 59):
        return params, i

    val = 0
    while i < n:
        b = data[i]
        if 48 <= b <= 57:
            if val < _PARAM_CAP:
                val = val * 10 + (b - 48)
                if val > _PARAM_CAP:
                    val = _PARAM_CAP
            i += 1
        elif b == 59:  # ';'
            if len(params) < max_params:
                params.append(val)
            val = 0
            i += 1
        else:
            break

    if len(params) < max_params:
        params.append(val)
    return params, i


def _rgb_percent_to_rgba(r_pct: int, g_pct: int, b_pct: int) -> bytes:
    r = (max(0, min(100, r_pct)) * 255 + 50) // 100
    g = (max(0, min(100, g_pct)) * 255 + 50) // 100
    b = (max(0, min(100, b_pct)) * 255 + 50) // 100
    return bytes((r, g, b, 255))


def _hls_sixel_to_rgba(hue_deg: int, lum_pct: int, sat_pct: int) -> bytes:
    # DEC VT340 Sixel HLS: 0=Blue, 120=Red, 240=Green (shifted +120 deg from standard HLS).
    h = (((hue_deg % 360) - 120) % 360) / 360.0
    l = max(0, min(100, lum_pct)) / 100.0
    s = max(0, min(100, sat_pct)) / 100.0
    rf, gf, bf = colorsys.hls_to_rgb(h, l, s)
    r = int(rf * 255.0 + 0.5)
    g = int(gf * 255.0 + 0.5)
    b = int(bf * 255.0 + 0.5)
    return bytes((r, g, b, 255))


def decode(payload: bytes) -> bytes:
    """Decode a Sixel DCS payload (after 'q', without terminator) into PNG bytes.

    Supports RGB (#Pc;2;R;G;B) and HLS (#Pc;1;H;L;S) color definitions,
    repeat introducer (!Pn<char>), raster attributes ("Pan;Pad;Ph;Pv),
    graphics carriage return ($), graphics new line (-), and transparent
    background. Enforces 2048x2048 max dimensions and 8M max pixel draws.
    """
    if not isinstance(payload, (bytes, bytearray, memoryview)):
        raise TypeError("payload must be bytes")

    if len(payload) > MAX_PAYLOAD_BYTES:
        raise ValueError(f"Sixel payload exceeds maximum size of {MAX_PAYLOAD_BYTES} bytes")

    data = payload if isinstance(payload, bytes) else bytes(payload)
    n = len(data)

    palette: dict[int, bytes] = dict(_VT340_PALETTE)
    current_color = _DEFAULT_COLOR

    x = 0
    y = 0
    raster_w = 0
    raster_h = 0
    max_x = 0
    max_drawn_y = 0
    max_band_y = 0
    pixel_draws = 0

    rows: dict[int, bytearray] = {}

    i = 0
    while i < n:
        b = data[i]
        i += 1

        if 63 <= b <= 126:  # '?' .. '~' Sixel data character
            count = 1
            while i < n and data[i] == b:
                count += 1
                i += 1

            new_x = x + count
            if new_x > MAX_WIDTH:
                raise ValueError(f"Sixel image width exceeds maximum of {MAX_WIDTH}")
            if y >= MAX_HEIGHT:
                raise ValueError(f"Sixel image height exceeds maximum of {MAX_HEIGHT}")

            if new_x > max_x:
                max_x = new_x
            band_bottom = y + 6
            if band_bottom > MAX_HEIGHT:
                band_bottom = MAX_HEIGHT
            if band_bottom > max_band_y:
                max_band_y = band_bottom

            bits = b - 63
            if bits:
                drawn_bottom = y + _HIGHEST_BIT_PLUS_1[bits]
                if drawn_bottom > MAX_HEIGHT:
                    raise ValueError(f"Sixel image height exceeds maximum of {MAX_HEIGHT}")
                if drawn_bottom > max_drawn_y:
                    max_drawn_y = drawn_bottom

                pixel_draws += _POPCOUNT[bits] * count
                if pixel_draws > MAX_PIXEL_DRAWS:
                    raise ValueError(f"Sixel pixel draws exceed maximum of {MAX_PIXEL_DRAWS}")

                start = x * 4
                end = new_x * 4
                fill = current_color if count == 1 else current_color * count
                for dy in _BIT_OFFSETS[bits]:
                    ry = y + dy
                    row = rows.get(ry)
                    if row is None:
                        row = bytearray(end)
                        rows[ry] = row
                    elif len(row) < end:
                        row.extend(b"\x00" * (end - len(row)))
                    row[start:end] = fill

            x = new_x

        elif b == 33:  # '!' Graphics repeat introducer
            count = 0
            while i < n:
                d = data[i]
                if 48 <= d <= 57:
                    if count < _PARAM_CAP:
                        count = count * 10 + (d - 48)
                        if count > _PARAM_CAP:
                            count = _PARAM_CAP
                    i += 1
                else:
                    break
            if count == 0:
                count = 1
            if i < n and 63 <= data[i] <= 126:
                ch = data[i]
                i += 1

                new_x = x + count
                if new_x > MAX_WIDTH:
                    raise ValueError(f"Sixel image width exceeds maximum of {MAX_WIDTH}")
                if y >= MAX_HEIGHT:
                    raise ValueError(f"Sixel image height exceeds maximum of {MAX_HEIGHT}")

                if new_x > max_x:
                    max_x = new_x
                band_bottom = y + 6
                if band_bottom > MAX_HEIGHT:
                    band_bottom = MAX_HEIGHT
                if band_bottom > max_band_y:
                    max_band_y = band_bottom

                bits = ch - 63
                if bits:
                    drawn_bottom = y + _HIGHEST_BIT_PLUS_1[bits]
                    if drawn_bottom > MAX_HEIGHT:
                        raise ValueError(f"Sixel image height exceeds maximum of {MAX_HEIGHT}")
                    if drawn_bottom > max_drawn_y:
                        max_drawn_y = drawn_bottom

                    pixel_draws += _POPCOUNT[bits] * count
                    if pixel_draws > MAX_PIXEL_DRAWS:
                        raise ValueError(f"Sixel pixel draws exceed maximum of {MAX_PIXEL_DRAWS}")

                    start = x * 4
                    end = new_x * 4
                    fill = current_color if count == 1 else current_color * count
                    for dy in _BIT_OFFSETS[bits]:
                        ry = y + dy
                        row = rows.get(ry)
                        if row is None:
                            row = bytearray(end)
                            rows[ry] = row
                        elif len(row) < end:
                            row.extend(b"\x00" * (end - len(row)))
                        row[start:end] = fill

                x = new_x

        elif b == 36:  # '$' Graphics carriage return
            x = 0

        elif b == 45:  # '-' Graphics new line
            x = 0
            y += 6
            if y > MAX_HEIGHT + 6:
                raise ValueError(f"Sixel image height exceeds maximum of {MAX_HEIGHT}")

        elif b == 35:  # '#' Color introducer
            params, i = _parse_params(data, i, n, max_params=5)
            pc = params[0] if params else 0
            if len(params) >= 2:
                pu = params[1]
                px = params[2] if len(params) > 2 else 0
                py = params[3] if len(params) > 3 else 0
                pz = params[4] if len(params) > 4 else 0
                if pc not in palette and len(palette) >= MAX_PALETTE_SIZE:
                    raise ValueError(f"Sixel palette exceeds maximum of {MAX_PALETTE_SIZE} entries")
                if pu == 2:
                    palette[pc] = _rgb_percent_to_rgba(px, py, pz)
                elif pu == 1:
                    palette[pc] = _hls_sixel_to_rgba(px, py, pz)
            current_color = palette.get(pc, _DEFAULT_COLOR)

        elif b == 34:  # '"' Set raster attributes: "Pan;Pad;Ph;Pv
            params, i = _parse_params(data, i, n, max_params=4)
            if len(params) >= 3 and params[2] > 0:
                if params[2] > MAX_WIDTH:
                    raise ValueError(f"Sixel raster width {params[2]} exceeds maximum of {MAX_WIDTH}")
                raster_w = max(raster_w, params[2])
            if len(params) >= 4 and params[3] > 0:
                if params[3] > MAX_HEIGHT:
                    raise ValueError(f"Sixel raster height {params[3]} exceeds maximum of {MAX_HEIGHT}")
                raster_h = max(raster_h, params[3])

        elif b == 27 or b == 156:  # ESC or ST (stop if encountered)
            break

        # Ignore whitespace / control chars (CR, LF, space, etc.)

    width = max(raster_w, max_x)
    height = max(raster_h, max_drawn_y) if raster_h > 0 else max_band_y

    if width == 0 or height == 0:
        width = max(1, width)
        height = max(1, height)

    if width > MAX_WIDTH or height > MAX_HEIGHT:
        raise ValueError(f"Sixel dimensions {width}x{height} exceed maximum of {MAX_WIDTH}x{MAX_HEIGHT}")

    stride = width * 4
    buf = bytearray(stride * height)
    for ry in range(height):
        row = rows.pop(ry, None)
        if row:
            row_len = min(len(row), stride)
            row_offset = ry * stride
            buf[row_offset : row_offset + row_len] = row[:row_len]
    rows.clear()

    from PIL import Image

    img = Image.frombuffer("RGBA", (width, height), buf, "raw", "RGBA", 0, 1)
    out = io.BytesIO()
    img.save(out, format="PNG")
    return out.getvalue()
