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

## Super Wallpapers

[Gallery and supported builds](../docs/super-wallpapers.md) · [Галерея и импорт](../docs/ru/super-wallpapers.md)

The [unified importer](import_wallpaper.py) and [Moon command](import_moon.py) point to the [same scripts delivered to Settings](../dots/.config/quickshell/flash-impulse/scripts/wallpapers). Keep APKs, ZIPs, decoded meshes, maps and generated thumbnails out of Git. Include only the port code, tests, release fingerprints and shell demonstrations.

1. **Identify** the local APK with `python3 brand/import_wallpaper.py --inspect "/path/to/Wallpaper.apk"`. The [catalog](../dots/.config/quickshell/flash-impulse/scripts/wallpapers/catalog.json) indexes the exact streams passed to the decoders. A separate whole-file SHA-256 supplies the release name. Confirm the package identity, rendering assets and layout before adding a digest.
2. **Prepare** with `uv run --no-build --no-project brand/import_wallpaper.py "/path/to/Wallpaper.apk"`. [Assets](../dots/.config/quickshell/flash-impulse/scripts/wallpapers/assets.py) reads Unity bundles, split files and Filament data. [Bake](../dots/.config/quickshell/flash-impulse/scripts/wallpapers/bake.py) prepares textures and [Quick 3D meshes](../dots/.config/quickshell/flash-impulse/scripts/wallpapers/scene_mesh.py). The importer checks the staged files before publishing the library index. Reimporting a package upgrades an older map set under the existing key.
3. **Select** through [WallpaperSource](../dots/.config/quickshell/flash-impulse/services/WallpaperSource.qml). `background.superWallpaper` is a pack key followed by a colon and a 1-based view number, with 0 reserved for automatic mountain lighting. An empty selection uses `background.moonSite`. A custom photo or video overrides both settings. [SceneSwitcher](../dots/.config/quickshell/flash-impulse/modules/ii/background/SceneSwitcher.qml) crossfades between two slots and drops the previous textures once the fade finishes.
4. **Animate** with [SceneCamera](../dots/.config/quickshell/flash-impulse/modules/ii/lock/SceneCamera.qml). It samples the visible pose when a flight changes direction. The lock surface and the desktop share one timeline across the protocol handoff. [SceneSlot](../dots/.config/quickshell/flash-impulse/modules/ii/background/SceneSlot.qml) loads [ModelScene](../dots/.config/quickshell/flash-impulse/modules/ii/background/ModelScene.qml) for version 2 data and retains [SuperScene](../dots/.config/quickshell/flash-impulse/modules/ii/background/SuperScene.qml) for older packs.

### Motion sources

[Tracks](../dots/.config/quickshell/flash-impulse/scripts/wallpapers/tracks.py) decodes Unity Animator playback rates, streamed cubic curves and constant channels. [Camera](../dots/.config/quickshell/flash-impulse/scripts/wallpapers/camera.py) evaluates the planetary controllers and samples their paths at 120 Hz during import. [Clouds](../dots/.config/quickshell/flash-impulse/scripts/wallpapers/clouds.py) reads the particle settings. The live player interpolates at the window's presentation rate. Keep shader parameters and the [runtime reader](../dots/.config/quickshell/flash-impulse/services/SuperWallpapers.js) in step when changing a channel.

[Stars](../dots/.config/quickshell/flash-impulse/scripts/wallpapers/stars.py) packs the Unity skybox into a sparse RGB atlas. Each nonempty 8 × 8 tile has a two-pixel gutter so filtering can read adjacent stars. The GLSL lookup uses the world-space viewing direction and a continuous sky angle. The camera controller supplies exposure and speeds. Filament Earth retains its own sky plane. Earlier flat sky textures still load until the next import.

| Package | Lock to desktop | Data to check |
| --- | ---: | --- |
| Earth 2.7 | 1,000 ms | EarthData anchors, live meridian, independent approach chart |
| Earth 2.6 | 1,100–1,280 ms | Unity transforms, speed and tilt for each location |
| Mars | 971–1,289 ms | Site-dependent camera travel, surface and chart thresholds |
| Saturn | 1,600 ms | Four AOD, six lock and two home poses, two particle systems |
| Snow Mountain 2.6 | 1,667 ms | Separate Animator channels for camera and target |
| Snow Mountain 2.7 | 3,600 ms window | Follow the target with a decay rate of 2.5 per second. Motion settles asymptotically. |
| Geometry | 2,000 ms | Six discs, material and light channels, three 10-second idle clips |

These are playback times for the current data sets with animations enabled. Each direction has its own timing. Earth 2.7 coasts another 5° in three seconds once locked. The Earth and Mars landing rigs keep the local rotation axis and follow the site pitch for 4.5 seconds at 0.75 per second. Cloud, rock and Geometry loops follow the shell's continuous animation policy. A transition can run with idle animation paused.

[Importer tests](../tests/test_super_wallpapers.py), [motion and mesh tests](../tests/test_wallpaper_motion.py) and [camera tests](../tests/tst_superwallpapers.qml) run without private assets. For a new edition, use a temporary `XDG_DATA_HOME`, try a clean import and a second import, and check all six directions, light and dark previews, interruption, portrait framing and multi-output unlock.

The [isolated surface test](../tests/surfaces.sh) can use a local gallery entry.
Choose a key from `--list` and append the view number. This example exercises
the fourth Earth landing on the 2.7.584 release. It uses a private Sway compositor
and a simulated password check. Running without the variable tests Orbit.

```bash
python3 brand/import_wallpaper.py --list
FLASH_TEST_WALLPAPER=earth-4da40c8b0a9b:4 bash tests/surfaces.sh
```

To exercise hardware rendering, set `FLASH_TEST_RENDER_NODE` to an accessible DRM render node in the same command. For example, on a machine with `/dev/dri/renderD128` run

```bash
FLASH_TEST_RENDER_NODE=/dev/dri/renderD128 FLASH_TEST_WALLPAPER=earth-4da40c8b0a9b:4 bash tests/surfaces.sh
```

## Moon

[Watch the flight and choose a landing site](../docs/moon.md) · [Порт и настройка на русском](../docs/ru/moon.md)

| AOD | Lock screen | Desktop |
| --- | --- | --- |
| ![Lunar phase in AOD](../docs/screenshots/moon-aod.jpg) | ![Lunar limb and satellite](../docs/screenshots/moon-lock.jpg) | ![Terrain at the fourth landing site](../docs/screenshots/moon-desktop.jpg) |

Flash-Impulse adapts Xiaomi’s Moon Super Wallpaper for Quickshell. The repository includes the
native renderer and [importer](import_moon.py). The APK and runtime maps stay on your machine.
The dedicated Moon command checks the complete file before decoding. It accepts
Xiaomi 2.7.584 and Ouxyl 2.6.557 and 2.6.563 fix1. These releases share the same artwork.
For example, `sha256sum "/path/to/Moon.apk"` for Ouxyl 2.6.563-08071126-ogl-fix1
(build `206000563`) should yield
`12c942cf16dd914b1486548cdc5d2a9cb5767933b78f0cb9524581485f446fad`.
Keep the APK, extracted textures and importer-generated thumbnails out of Git.

Run from the repository root with [uv](https://docs.astral.sh/uv/) installed.
Replace the path with your local package. The first run downloads Python
dependencies into an isolated environment.

```bash
uv run --no-build brand/import_moon.py "/path/to/Moon.apk"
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

Choose a built-in wallpaper under **Settings → Appearance → Wallpaper**.
With **Interactive wallpaper** enabled, the gallery lets you switch scenes.
With `background.superWallpaper` empty, `background.moonSite` selects Orbit (0) or Moon (1–5, default 4
after import). Orbit remains available without the package. Switching to a
custom image or video takes precedence over the interactive scene.

### From the package to the frame

1. **Import.** The original 8192 × 4096 base color and normal maps become one 4096 × 2048 image. Its three channels store luminance and two tangent-space normal components. For each site, the importer fits a local basis and an inverse UV map to the Filament mesh. It publishes `moon.json` after replacing the image files.
2. **Select.** [WallpaperSource](../dots/.config/quickshell/flash-impulse/services/WallpaperSource.qml) checks the manifest version, five bases and spans. [The gallery](../dots/.config/quickshell/flash-impulse/modules/settings/LiveWallpaperChooser.qml) changes the site without changing the underlying theme path. The [desktop](../dots/.config/quickshell/flash-impulse/modules/ii/background/Background.qml) uses the theme-specific still during the first decode. [The app drawer](../dots/.config/quickshell/flash-impulse/modules/ii/overview/DrawerBackdrop.qml) uses the same selection behind its blur.
3. **Project.** [Orbit.qml](../dots/.config/quickshell/flash-impulse/modules/ii/background/Orbit.qml) hosts Orbit, Moon and the shared scene switcher. [MoonMaps](../dots/.config/quickshell/flash-impulse/modules/ii/background/MoonMaps.qml) requests the globe at 3072 × 1536. It requests a square chart at 2560 pixels, or 4096 if the output extent times the device pixel ratio exceeds 2560. Each chart keeps its own projection during the 320 ms site change.
4. **Move.** [MoonMotion.js](../dots/.config/quickshell/flash-impulse/modules/ii/background/MoonMotion.js) composes rotations in Filament’s Y-X-Z order. It interpolates the globe and light independently along quaternion arcs. The lock shot uses one of three lighting groups with five angles each. The camera’s distance and field of view follow separate tracks. A regular unlock pulls back for 500 ms and descends for 1000 ms. Direct unlock from AOD skips the pullback.
5. **Hand off.** [MoonCamera](../dots/.config/quickshell/flash-impulse/modules/ii/lock/MoonCamera.qml) samples one flight for all displays. After authentication, the [lock surface](../dots/.config/quickshell/flash-impulse/modules/ii/lock/Lock.qml) presents the first 450 ms of a regular unlock or 610 ms of a direct AOD unlock, at normal speed. The desktop receives the pose at that boundary and continues the remaining motion. A reversal starts from the current pose, including satellite position and lens.
6. **Settle.** AOD estimates phase from the mean synodic month on entry. Lock shots can turn another three degrees over three seconds. At rest the camera stops. Power saving scales durations to 65% and suppresses the final drift and spacecraft.

The [camera tests](../tests/tst_moon.qml) cover both handoffs, projection, phase, interruption and the spacecraft path. [Importer tests](../tests/test_moon_import.py) run without a downloaded APK. For an end-to-end import check, point `XDG_DATA_HOME` at a temporary directory and compare the generated file set with the table below.

| Generated files | Purpose |
| --- | --- |
| `globe.jpg`, `site-1.jpg` through `site-5.jpg` | Globe and local terrain charts |
| `preview-{1…5}-{dark,light}.jpg` | Ten 640 × 400 stills for the gallery, colors and fallbacks |
| `satellite.png` | 12 × 8 tiles of 128 × 128 pixels |
| `moon.json` | Layout version, per-site basis and span, spacecraft availability |

## Rebuild the shaders

Run the block from the checkout root using Qt Shader Tools. Change the
`qsb` path if Qt is installed elsewhere. The shell loads the compiled
`.frag.qsb` files. Qt caches each program by URL across shell reloads.
Commit the source, compiled output and regenerated `ShaderUrls.js` together.

```bash
cd dots/.config/quickshell/flash-impulse/modules/ii/background
qsb=/usr/lib/qt6/bin/qsb
for shader in orbit moon planet saturn mountain geometry approach clockShade; do
    "$qsb" --glsl '300 es,150,330' --qsbversion 65 -o "$shader.frag.qsb" "$shader.frag"
done
cd - >/dev/null
python3 brand/shader_urls.py
```

Qt Quick 3D compiles the material snippets under `materials/` at runtime. Compare the settled scene with the static wallpaper and check interrupted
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
gate recurring motion. The [wallpaper surface](../dots/.config/quickshell/flash-impulse/modules/ii/background/Orbit.qml)
handles lock transitions separately from continuous desktop motion.
