<div align="center">
  <img src="brand/logo.svg" width="76" alt="">

# Flash-Impulse

**A Hyprland desktop built with Quickshell**

[Install](#install) · [Super Wallpapers](#super-wallpapers) · [Moon](#moon) · [Handbook](docs/README.md) · [Shortcuts](docs/shortcuts.md) · [Recovery](docs/desktop-recovery.md) · [Русский](README.ru.md)

[![CI](https://github.com/flashback7766/Flash-Impulse/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/flashback7766/Flash-Impulse/actions/workflows/ci.yml)
[![License](https://img.shields.io/badge/license-GPL--3.0-383b40)](LICENSE)

</div>

<picture>
  <source media="(prefers-color-scheme: light)" srcset="docs/screenshots/desktop-light.jpg">
  <img src="docs/screenshots/desktop-dark.jpg" width="100%" alt="Orbit desktop with a clock, live CPU, RAM and GPU graphs, and a battery gauge">
</picture>

Right-click the wallpaper to arrange your desktop. Give a terminal its own place beside the clock, share the layout across monitors, or keep each screen different. Click the desktop clock to lock straight into the always-on display. The included **Orbit** wallpaper moves between all three views. Import [Xiaomi Super Wallpapers](#super-wallpapers) to land in a Martian canyon or watch the sunset over Snow Mountain.

## Install

Arch Linux and CachyOS are the primary targets. Read the [installation guide](docs/installation.md) before using an existing account or another distribution.

> [!IMPORTANT]
> Installation can replace entire config directories, including `~/.config/quickshell`. Back up your files first. The installer snapshots [selected paths](docs/installation.md#backup-coverage) and can also change packages, groups and services.

```bash
git clone --recurse-submodules https://github.com/flashback7766/Flash-Impulse.git ~/Flash-Impulse
cd ~/Flash-Impulse
./install.sh install --dry-run
```

Review the preview, then run **`./install.sh`** as your regular user. Select components with **Space**. After installation, sign out and choose **Hyprland** at login. The supplied setup expects the regular session without UWSM.

Already installed? See [Update](docs/installation.md#update), [Roll back](docs/installation.md#roll-back) or [Recover a missing shell](docs/desktop-recovery.md).

## First five minutes

| Try this | What happens |
| --- | --- |
| Tap **Super** | Browse apps, drag them into folders or type a name. **Ctrl+Space** opens the command palette inside the drawer. |
| **Super+I** | [Search settings](docs/settings.md). Pick a floating or continuous bar, then choose the right panel independently. |
| **Super+N** | Open quick controls and notifications. Expand Wi-Fi, Bluetooth or the mixer in place. |
| **Super+Enter** · **Super+Grave** | Open a terminal or toggle the drop-down terminal with the key above Tab. |
| **Super+Tab** · **Super+V** | Switch workspaces visually or open clipboard history. |
| **Super+L** · **Super+Alt+L** | Lock normally or go straight to AOD. |
| **Super+/** | See the shortcut sheet. The supplied keyboard layouts are US and Russian, switched with **Alt+Shift**. |

| [App drawer](docs/desktop.md#app-drawer) | [Desktop settings](docs/settings.md) |
| --- | --- |
| ![Grid of applications over the Orbit wallpaper](docs/screenshots/app-drawer.jpg) | ![Light, dark and automatic themes with desktop layout and game controls](docs/screenshots/settings-dark.png) |

## Super Wallpapers

Wake up above Earth, fly through Saturn’s rings or watch the light shift across Snow Mountain. **Earth, Mars, Saturn, Snow Mountain, Geometry and Moon** run in Quickshell. One camera follows you from the always-on display through the lock screen to the desktop.

<picture>
  <source media="(prefers-reduced-motion: reduce)" srcset="docs/screenshots/super-wallpapers.jpg">
  <img src="docs/screenshots/super-wallpapers.webp" width="100%" alt="Quickshell transitions for Earth, Mars, Saturn, Snow Mountain and Geometry">
</picture>

Bring your own APK or supported port ZIP to **Super+I → Appearance → Wallpaper**. Install **Qt Quick 3D** for the 3D scenes. If you already have a gallery, import the same files again to enable the package camera paths, terrain and six Saturn views. Orbit is included.

[See the gallery](docs/super-wallpapers.md#import) · [Tested Xiaomi and Ouxyl builds](docs/super-wallpapers.md#tested-packages) · [Inside the port](docs/super-wallpapers.md#inside-the-port)

## Moon

Flash-Impulse ports **Xiaomi’s Moon Super Wallpaper** to Hyprland. Wake to one of 15 lunar views. Unlock to watch the camera pull back, turn and descend to one of five landing sites. Open the app drawer and the same terrain stays behind your icons.

<picture>
  <source media="(prefers-reduced-motion: reduce)" srcset="docs/screenshots/moon-lock.jpg">
  <source media="(prefers-color-scheme: light)" srcset="docs/screenshots/moon-flight-light.webp">
  <img src="docs/screenshots/moon-flight-dark.webp" width="100%" alt="Quickshell recording of a lunar flyby from lock screen to desktop, then out to AOD and back">
</picture>

Quickshell renders the flight locally and shares the camera across displays. The port reads artwork from your own Moon APK during setup. Orbit works out of the box.

[Set up Moon](docs/moon.md#setup) · [See the stills](docs/moon.md) · [Inside the port](docs/moon.md#inside-the-port)

## From desktop to lock screen

| [Lock screen](docs/lock-screen.md) | [Always-on display](docs/lock-screen.md#always-on-display) |
| --- | --- |
| ![Orbit with a single password field](docs/screenshots/lock-screen.jpg) | ![Dim clock above the Orbit eclipse](docs/screenshots/always-on.jpg) |

All monitors lock together. One password field follows the pointer or touch. AOD starts after **10 seconds** by default and limits supported displays to **40%** brightness. The physical power button retains its system action.

## Make it yours

- **[Desktop widgets](docs/widgets.md)** · Edit nine widgets, including a live terminal, Fastfetch, notes and a media player. Adjust fonts, opacity, blur and size for each one.
- **[Audio, hardware and games](docs/system.md)** · Tune ten equalizer bands, check network throughput and GPU load, or pause automatic Game Mode.
- **[AI sidebar](AI_SIDEBAR.md)** · Press **Super+A**, then **Ctrl+M → Providers**. Connect a local server or a hosted model. AI is optional. Review the [permission modes](AI_SIDEBAR.md#permissions) before enabling tools.
- **[Scripting](docs/ipc.md)** · Control panels, lock state and display layouts through the shell's IPC interface.

[All guides](docs/README.md) · [Contributing](.github/CONTRIBUTING.md) · [Project status](ROADMAP.md) · [Report an issue](https://github.com/flashback7766/Flash-Impulse/issues)

## Credits and license

Maintained by [flashback7766](https://github.com/flashback7766). Flash-Impulse builds on [end-4/dots-hyprland](https://github.com/end-4/dots-hyprland) and [better-ii-ai](https://github.com/flashback7766/Flash-Impulse/commit/2d6096ba7d0d360457b316cac4eb0321a83d43dd). Thanks to the upstream authors and contributors.

[GPL-3.0](LICENSE) · [Third-party notices](licenses/README.md) · [Artwork](brand/README.md)
