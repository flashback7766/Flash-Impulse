# Moon for Hyprland

[Handbook](README.md) · [Русский](ru/moon.md) · [Setup](#setup) · [Inside the port](#inside-the-port) · [Troubleshooting](#troubleshooting)

**Moon** brings Xiaomi’s Moon Super Wallpaper to Quickshell. A lunar disk sits below the clock on the always-on display (AOD). Wake the screen to approach the illuminated edge. After authentication the camera pulls back, turns and descends toward your selected crater. The terrain stays in place under your widgets when the camera stops.

| Always-on display | Lock screen | Desktop |
| --- | --- | --- |
| ![Lunar phase below the clock against a dark sky](screenshots/moon-aod.jpg) | ![Moonlit craters, password field and a satellite at bottom right](screenshots/moon-lock.jpg) | ![Clock and bar above the surface at Moon 4](screenshots/moon-desktop.jpg) |

**[Watch the night flight](screenshots/moon-flight-dark.webp)** · **[Watch the daylight flight](screenshots/moon-flight-light.webp)**

Recorded in an isolated Hyprland session with simulated authentication. Each loop travels from the lock screen to the desktop and back through AOD.

## Setup

Flash-Impulse ships with [Orbit](lock-screen.md#orbit), the Moon renderer and an importer. Supply your own [Xiaomi Moon 2.6.563-08071126-ogl-fix1](https://www.apkmirror.com/apk/ouxyl/the-moon-super-wallpapers-ouxyls-mod/the-moon-super-wallpapers-ouxyls-mod-alpha-2-6-563-08071126-ogl-fix1-release/the-moon-super-wallpapers-ouxyls-port-alpha-2-6-563-08071126-ogl-fix1-android-apk-download/)) APK (`com.miui.miwallpaper.moon`, build `206000563`). The importer supports this exact file and reads its assets without running Android code.

1. Install [uv](https://docs.astral.sh/uv/). Replace the quoted path below with the full path to your APK. Run as your regular user. The first run may download Python dependencies.
2. Wait for `Installed at`. The importer verifies the [file’s SHA-256](../brand/README.md#moon) before extraction. The result takes about 56 MiB.

```bash
cd ~/Flash-Impulse
uv run --no-build brand/import_moon.py "/path/to/Moon.apk"
```

3. Open **Super+I → Appearance → Wallpaper**. If you use your own image or video, keep its path for later and click **Restore default wallpaper** beside **Choose file**.
4. Enable **Interactive wallpaper** and pick a site from **Moon 1** to **Moon 5**. The screenshot shows **Moon 4**. Select **Orbit** to go back. You can switch between them without repeating the import.

![Wallpaper settings with the Moon guide link, Orbit and five landing sites](screenshots/moon-settings-en.jpg)

The preview’s **How to add Moon** link opens these instructions before import. It becomes **Moon guide** afterwards. The same gallery appears under **Shell → Lock screen → Wallpaper and clock**. Use the [built-in Quickshell lock](lock-screen.md) for the transitions.

## Take a flight

Press **Super+Alt+L** or click the desktop clock widget. Once AOD appears, move the pointer and unlock the session. Another lock can show a different angle while keeping your selected landing site.

| Transition | What to watch for |
| --- | --- |
| Desktop → lock | **Super+L** pulls away from the terrain into one of 15 views. A satellite occasionally flies past the lunar edge. |
| Lock → AOD | After the [configured delay](lock-screen.md#always-on-display), or on **Esc** in an empty password field, the disk comes fully into view. The lunar phase determines how much is lit. |
| AOD → lock | Touch the screen, move the pointer or start typing to approach the Moon. The first password character counts. |
| Lock → desktop | After authentication the camera pulls back for half a second and descends for a second. The desktop accepts input before landing. |
| Desktop → AOD | Click the clock widget or press **Super+Alt+L** to lock every screen and go straight to AOD. |
| AOD → desktop | A successful fingerprint check in AOD starts the descent directly, skipping the initial pullback. |

Timings assume standard motion speed. Waking halfway through a transition continues from the current camera position. Power saving shortens flights and skips the satellite and the slow turn after locking.

## Across the shell

| Daylight lock screen | App drawer |
| --- | --- |
| ![The Moon against a pale sky with the clock at top left](screenshots/moon-light.jpg) | ![App grid above the blurred lunar terrain](screenshots/moon-drawer.jpg) |

- **Desktop.** Move the [clock widget](widgets.md) and lock the screen. The lock scene follows that placement on each display. The shader lowers the brightness of sunlit rock behind light clock text.
- **Multiple displays.** Screens share the shot and flight timing. Each screen gets framing for its aspect ratio. One password field follows the pointer or touch.
- **App drawer.** Tap **Super** to see the same landing site behind your apps. The drawer renders the wallpaper alone at a quarter of each dimension before applying blur. With effects off it uses a still.
- **Pointer and touch.** Moving the pointer or tapping empty space produces a small response. [Game Mode](system.md#games-and-power) suspends these effects while keeping finite lock transitions.

## Inside the port

| Component | What Flash-Impulse does |
| --- | --- |
| [Importer](../brand/import_moon.py) | Reads ASTC textures and Filament geometry. Fits five 4096 × 4096 terrain maps to the globe using the mesh coordinates. Renders the spacecraft model at 96 orientations. |
| [Motion](../dots/.config/quickshell/flash-impulse/modules/ii/background/MoonMotion.js) | Adapts five landing positions, 15 lock angles and three lighting setups to desktop displays. Interpolates lunar rotation and sunlight separately. Estimates the lunar phase locally on entry to AOD. |
| [Camera](../dots/.config/quickshell/flash-impulse/modules/ii/lock/MoonCamera.qml) and [lock](../dots/.config/quickshell/flash-impulse/modules/ii/lock/Lock.qml) | The desktop receives the camera position, rotation, field of view and lighting at the handoff. All outputs continue the same flight. |
| [Shader](../dots/.config/quickshell/flash-impulse/modules/ii/background/moon.frag) | Intersects each viewing ray with a sphere, lights craters from the normal map and brings out local terrain detail during approach. The Moon can occlude the satellite. |
| [Terrain loader](../dots/.config/quickshell/flash-impulse/modules/ii/background/MoonMaps.qml) | Keeps the globe and one selected chart at rest. A second chart loads when you change sites. The previous reference is released after the crossfade. |

Qt Quick renders the scene without an Android runtime or a looping video decoder. Camera updates stop once the motion settles. [Rebuild the shaders](../brand/README.md#rebuild-the-shaders) · [Camera tests](../tests/tst_moon.qml)

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| `Moon import failed` | Compare the build and digest. Renaming a different release will still fail verification. |
| Only Orbit is available | Check for `moon.json` in the import directory, select a stock wallpaper and enable interactive wallpaper. Reopen Settings. |
| The flight works but no satellite appears | Only some shots include it. If you imported an early version, repeat the import to generate `satellite.png`. Check power saving. |
| The image stays still | Custom wallpaper files take priority. Motion requires a Qt graphics backend with shader support. An external Hyprlock session uses its own background. |

The import directory is `${XDG_DATA_HOME:-$HOME/.local/share}/flash-impulse/moon/`. If the running shell misses the new files, save work in open panels and use **Ctrl+Super+R** while unlocked. See [recovery](desktop-recovery.md) for details.
