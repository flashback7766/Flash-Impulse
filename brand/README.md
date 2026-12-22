# Flash-Impulse artwork

[Handbook](../docs/README.md) · [Choose a scene](../docs/lock-screen.md) · [Русский](../docs/ru/lock-screen.md) · [Contribution guide](../.github/CONTRIBUTING.md)

| Orbit in daylight | Orbit at night |
| --- | --- |
| ![Light Orbit with the continuous bar](../docs/screenshots/desktop-light.jpg) | ![Dark Orbit with floating panels](../docs/screenshots/desktop-dark.jpg) |

Orbit pairs an ivory arc with a matte blue foreground and a warm horizon.
The dark edition uses the same geometry, with charcoal and slate surfaces.
The upper left stays quiet for the desktop clock and bar. Both editions
cover a 16∶10 screen and keep the focal point inside a centered 16∶9 crop.

## Rebuilding the artwork

Run these commands from the repository root with Python 3, NumPy and Pillow. The
[renderer](render_wallpapers.py) overwrites the generated artwork. Review the
result with `git diff --stat` and keep the installed logo in sync.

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

## Moon

Moon is an optional native scene for Quickshell. The repository includes the
renderer and [importer](import_moon.py). The Android package and its images
stay on your machine. Use your own copy of **Moon 2.6.563-08071126-ogl-fix1**
(`com.miui.miwallpaper.moon`, build `206000563`). Only the layout of this build
is supported. The importer checks its SHA-256 before decoding any texture.
For a manual comparison, `sha256sum "/path/to/Moon.apk"` should yield
`12c942cf16dd914b1486548cdc5d2a9cb5767933b78f0cb9524581485f446fad`.
Keep the APK, extracted textures and generated previews out of Git.

Run from the repository root with [uv](https://docs.astral.sh/uv/) installed.
Replace the path with your local package. The first run downloads Python
dependencies into an isolated environment.

```bash
uv run --no-build brand/import_moon.py "/path/to/Moon.apk"
qs -c flash-impulse ipc call desktop restart
```

The importer reads the ASTC textures and [Filament mesh layout](https://github.com/google/filament/blob/main/libs/filameshio/include/filameshio/filamesh.h)
as data. It never launches the Android app. The globe, five 4096 × 4096
terrain maps, spacecraft atlas and theme previews occupy about 56 MiB under
`${XDG_DATA_HOME:-~/.local/share}/flash-impulse/moon/`. Only the selected
terrain map is needed at rest. Qt scales it to the display.

If you imported Moon before the flight animations were added, the camera
works with your existing maps. Repeat the import to update the previews and
enable occasional satellite flybys on the lock screen. The importer renders
the 3D model into a small atlas so the shell needs no extra 3D runtime.
Power saving skips flybys.

The camera uses the package's rotation order, five landing positions,
15 lock angles and separate lens and distance tracks. The desktop renderer
adapts the framing to the monitor, keeps the clock readable in both palettes
and estimates lunar phase locally on each entry to AOD. It samples a single
timeline for all screens, including when a wake interrupts another transition.
The scene stops updating when the movement settles.

Choose a built-in wallpaper under **Settings → Appearance → Wallpaper**.
With **Interactive wallpaper** enabled, the gallery lets you switch scenes.
`background.moonSite` in `config.json` selects Orbit (0) or Moon (1–5, default 4
after import). Orbit remains available without the package. Switching to a
custom image or video takes precedence over the interactive scene.

## Rebuild the shaders

Run the block from the checkout root using Qt Shader Tools. Change the
`qsb` path if Qt is installed elsewhere. The shell loads the compiled
`.frag.qsb` files, so include both source and compiled output in shader changes.

```bash
cd dots/.config/quickshell/flash-impulse/modules/ii/background
qsb=/usr/lib/qt6/bin/qsb
"$qsb" --glsl '300 es,150,330' --qsbversion 65 -o orbit.frag.qsb orbit.frag
"$qsb" --glsl '300 es,150,330' --qsbversion 65 -o moon.frag.qsb moon.frag
```

Compare the settled scene with the static wallpaper and check interrupted
wake and unlock transitions. Run the offscreen tests and the optional
[headless session tests](../.github/CONTRIBUTING.md#additional-checks-by-change)
before checking real monitors. Record the refresh rate and frame times for
performance claims.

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
Use `Impulse.ms()` for ordinary duration changes and `Impulse.continuous` to
gate recurring motion. The [Orbit and Moon surface](../dots/.config/quickshell/flash-impulse/modules/ii/background/Orbit.qml)
handles lock transitions separately from continuous desktop motion.
