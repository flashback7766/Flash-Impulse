# Flash-Impulse artwork

Orbit pairs an ivory arc with a matte blue foreground and a warm horizon.
The dark edition uses the same geometry, with charcoal and slate surfaces.
The upper left stays quiet for the desktop clock and bar. Both editions
cover a 16∶10 screen and keep the focal point inside a centered 16∶9 crop.

## Rebuilding the artwork

Run these commands from the repository root with Python 3, NumPy and Pillow.

```bash
python3 brand/render_wallpapers.py
cp brand/logo.svg dots/.local/share/icons/flash-impulse.svg
```

The renderer defines the geometry, gradients and palettes. It writes
[wallpaper.svg](wallpaper.svg) as an editable light vector and the two
5120 × 3200 desktop PNGs under `dots/.config/quickshell/flash-impulse/assets/images`.

| Theme | File |
| --- | --- |
| Light | `default_wallpaper.png` |
| Dark | `default_wallpaper_dark.png` |

The PNG renderer evaluates the gradients in floating point and adds a small
amount of deterministic dither before quantization to prevent contour rings.
It processes strips of 128 rows to bound working memory. Both editions use
the same sampling grid. The shell scales the images for each monitor.

[logo.svg](logo.svg) is the app and shell badge. The installed copy is
resolved by `Quickshell.iconPath("flash-impulse")`.

## Shell styling

Use the shared metrics in [Impulse.qml](../dots/.config/quickshell/flash-impulse/modules/common/Impulse.qml)
for new QML surfaces. The shell palette supports light and dark modes.
Keep the warning, error and accessibility colors on their semantic roles.

| Element | Corner radius | Typical spacing |
| --- | --- | --- |
| Small artwork and badges | `smallRadius` (5) | `tightGap` (4) |
| Buttons and fields | `controlRadius` (7) | `iconGap` (6) and `controlInset` (10) |
| Cards and floating bar groups | `cardRadius` (10) | `gap` (8) and `cardInset` (12) |
| Panels and dialogs | `panelRadius` (12) | `groupGap` (12) and `panelInset` (16) |

Use `compactHeight` (32), `controlHeight` (36), `rowHeight` (40) or
`touchHeight` (44) according to density. Allow extra height for wrapping.
Use `pageMargin(width)` for the horizontal alignment of headings and content.
Round indicators, switch tracks and avatars keep their intrinsic geometry.
