# Super Wallpapers for Hyprland

[Handbook](README.md) · [Русский](ru/super-wallpapers.md) · [Import](#import) · [Tested packages](#tested-packages) · [Troubleshooting](#troubleshooting)

Wake to the Earth above the horizon, then unlock and land on a shipwreck beach. Or let the light change over Snow Mountain through the day. Flash-Impulse renders Xiaomi’s Super Wallpapers in Qt Quick across the always-on display (AOD), lock screen, desktop and app drawer. **Orbit** is included. For the other scenes, supply your own package.

<picture>
  <source media="(prefers-reduced-motion: reduce)" srcset="screenshots/super-wallpapers.jpg">
  <img src="screenshots/super-wallpapers.webp" width="100%" alt="Earth, Mars, Saturn, Snow Mountain and Geometry in Quickshell">
</picture>

These frames come from the Quickshell scenes in an isolated session with a fixed clock. [Open a still](screenshots/super-wallpapers.jpg) · [Watch the Moon flight](moon.md#take-a-flight)

## Import

1. Install [uv](https://docs.astral.sh/uv/) for your user. The importer uses Python 3.12 or 3.13 and may download Python and wheels on the first run. The five new scenes use EGL and OpenGL 3.3 during preparation. The desktop uses the Qt Quick graphics backend.
2. Open **Super+I → Appearance → Wallpaper**. Choose **Import wallpapers** or the **+ APK / ZIP** tile. Select one or more local files from the [table below](#tested-packages). Leave Settings open until you see the number of packages ready. You can switch pages during import.
3. Enable **Interactive wallpaper**. If you use a photo or video, switch to the default wallpaper first. Keep the path to your custom file if you want to restore it later.
4. Pick a scene. When several editions have distinct assets, select a version below the gallery. The next row selects a landing site, camera view, palette or lighting. Select **Orbit** to return to the included wallpaper. Your imported packs stay available.

![English gallery with two editions of Earth and five landing sites](screenshots/super-settings-en.jpg)

You can also use **Shell → Lock screen → Wallpaper and clock**. For the full flight, choose the [built-in lock screen](lock-screen.md). Click the desktop clock or press **Super+Alt+L** to lock straight into AOD. Move the pointer to wake, then unlock. Try **Super+L** for the direct route to the lock screen.

## Tested packages

Choose one edition per scene to start. The links identify releases. Use files you have the right to use. The installer ships the renderers and importer, without APKs or generated maps.

| Scene | Xiaomi APK | Ouxyl port | What you can choose |
| --- | --- | --- | --- |
| Earth | [2.7.584](https://xmfirmwareupdater.com/apps/com.miui.miwallpaper.earth/207000584/), 2.6.558 | 2.6.561 | Cove, Terraces, Ice, Shipwreck, Ridge |
| Mars | [2.6.579](https://xmfirmwareupdater.com/apps/com.miui.miwallpaper.mars/206000579/) | 2.6.561 | Highlands, Canyon, Crater, Valley, Dunes |
| Saturn | [2.6.578](https://xmfirmwareupdater.com/apps/com.miui.miwallpaper.saturn/206000578/) | 2.6.561 | Rings, Orbit view, Polar view |
| Snow Mountain | [2.7.584](https://xmfirmwareupdater.com/apps/com.miui.miwallpaper.snowmountain/207000584/), 2.6.572 | 2.6.561 | Local time or seven fixed lighting conditions |
| Geometry | [2.7.578](https://xmfirmwareupdater.com/apps/com.miui.miwallpaper.geometry/207000578/) | 2.7.561 | Rose, Glacier |
| [Moon](moon.md) | [2.7.584](https://xmfirmwareupdater.com/apps/com.miui.miwallpaper.moon/207000584/) | 2.6.557, [2.6.563 fix1](moon.md#setup) | Five landing sites, 15 lock views |

In [Ouxyl’s port archive](https://telegra.ph/Download-02-14-12), **NonRoot** denotes a standalone APK. The **Root** ZIPs were also tested for Earth, Geometry, Moon, Saturn and Snow Mountain. The importer looks for one `system/priv-app/SuperWallpaper…/SuperWallpaper….apk` inside the ZIP. It ignores Android overlays, installers and shell scripts. Use the standalone APK for Mars. An arbitrary ZIP of several APKs is unsupported.

**Snow Mountain** uses the computer’s local clock. Dawn starts at 05:00, Morning at 08:00, Noon at 12:00, Golden hour at 17:00, Sunset at 18:40, Twilight at 19:20 and Night at 20:00. The automatic tile shows the current phase. Pick a fixed tile to keep that light all day.

### How versions work

The [catalog](../dots/.config/quickshell/flash-impulse/scripts/wallpapers/catalog.json) identifies the data used for rendering, even if the file was renamed. A known APK gets its release label. A repack with identical graphics and motion data can appear as `Compatible` with a short identifier. Unknown data is rejected before native decoding. Identification here covers wallpaper data only. Flash-Impulse never installs or runs the Android package.

Earth 2.6.558 and the 2.6.561 port share one set of maps. The three Moon builds also share a set. This is why 15 tested APKs produce 12 data sets. Some releases have only subtle visual differences. Each new family remembers the last edition and view you chose.

### Command line

Run from the checkout as your regular user. Replace the example paths with local files.

```bash
cd ~/Flash-Impulse
python3 brand/import_wallpaper.py --inspect "/path/to/Earth.apk" "/path/to/Saturn.zip"
uv run --no-build --no-project brand/import_wallpaper.py "/path/to/Earth.apk" "/path/to/Saturn.zip"
python3 brand/import_wallpaper.py --list
```

The installed copy is `~/.config/quickshell/flash-impulse/scripts/wallpapers/import_wallpaper.py`. Inspection and listing work with standard Python. An import skips complete packs. Add `--force` before the paths to regenerate them. A bad selection leaves successful imports available and gives the command a nonzero exit status.

The new maps and `library.json` live in `${XDG_DATA_HOME:-$HOME/.local/share}/flash-impulse/wallpapers/`. All tested editions of the five new scenes together use about 249 MiB here. Moon keeps its existing `../moon/` directory (about 56 MiB) and works even if it predates the library. The original packages are only needed for reimport.

## Inside the port

- **Earth and Mars** use a lit sphere in orbit. As the camera descends it blends into an intermediate map and then the projected terrain with depth. The importer handles both Unity and Filament data.
- **Saturn** renders the planet, ring shadows, stars and foreground rocks at different depths. The three camera views were designed for the desktop.
- **Snow Mountain** separates the sky, terrain, depth and clouds. It reads the camera and exposure curves from the Unity or Filament package.
- **Geometry** follows six sets of motion tracks from Unity. Qt shades the moving forms in two palettes designed for Flash-Impulse.
- **[Moon](moon.md#inside-the-port)** retains its own camera, phases and occasional spacecraft.

The flight paths and framing are adapted to monitor proportions. The lock and desktop share one camera timeline across screens. A wake or unlock during a flight continues from its current pose. The outgoing pack is released after the transition. [Renderer and shader notes](../brand/README.md#super-wallpapers)

## Troubleshooting

| Symptom | Check |
| --- | --- |
| Only Orbit appears | Check **Interactive wallpaper** and the default image. After a first command-line import, reopen Settings. A custom photo or video takes priority. |
| Unknown wallpaper data | Run `--inspect` and compare the edition with the table. For a new version, report the package name, build number and short identifier. Keep the APK private. |
| Import fails before preview generation | Check that `uv` is on the session’s PATH and can fetch wheels. For an EGL error, check the OpenGL driver in your desktop session. |
| A preview or a map is missing | Repeat the command with `--force`. If the shell still has stale images, save your work in shell panels and [reload while unlocked](desktop-recovery.md). |
| The desktop works but the lock stays static | Check that the Quickshell lock is active. An external locker such as Hyprlock draws its own background. |
