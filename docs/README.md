# Flash-Impulse handbook

[Project home](../README.md) · **English** · [Русский](ru/README.md)

Start with **Super+I** for settings or **Super+/** for shortcuts. Here **Super** means the key with the Windows or Linux logo. The guides describe the shipped defaults. Existing files under `~/.config/hypr/custom` can change them.

| I want to… | Open |
| --- | --- |
| Preview an install, update or restore files | [Installation and backups](installation.md) |
| Find a key, change focus or switch workspaces with a touchpad | [Keyboard, mouse and gestures](shortcuts.md) |
| Find a setting by category or open a page directly | [Settings index](settings.md) |
| Set up the bar, right panel, app drawer and theme | [Everyday desktop](desktop.md) |
| Move a widget, sync screens or reconnect to a terminal | [Widgets and terminal](widgets.md) |
| Adjust AOD brightness, the lock style or Orbit | [Lock screen and wallpapers](lock-screen.md) |
| Choose a scene, import Xiaomi APKs and switch between ports | [Super Wallpapers](super-wallpapers.md) |
| See the Moon flight, import Xiaomi’s artwork or pick a landing site | [Moon for Hyprland](moon.md) |
| Tune sound, read the meters, record a region or translate a screen | [Audio, resources and capture](system.md) |
| Add a provider, rotate a key or understand an approval | [AI sidebar](../AI_SIDEBAR.md) |
| Trigger an action from a script | [IPC reference](ipc.md) |
| Restore a panel, recover from a Qt update or fix a display layout | [Diagnostics and recovery](desktop-recovery.md) |

## Where your changes go

The checkout and the running desktop are separate copies. Pulling commits updates the checkout. The installer or update command deploys the files. These paths assume standard XDG locations.

| Path | Purpose |
| --- | --- |
| `~/Flash-Impulse/` | Sources, tests, installer and this handbook |
| `~/.config/hypr/custom/` | Personal Lua overrides, including apps, rules and shortcuts |
| `~/.config/hypr/monitors.lua` | Confirmed display configuration |
| `~/.config/quickshell/flash-impulse/` | Deployed QML, scripts and assets. Deployment can replace local edits here. |
| `~/.config/flash-impulse/config.json` | Shell preferences managed by Settings |
| `~/.local/state/quickshell/states.json` | Persistent shell state, including `desktopLayouts` |
| `~/.local/state/quickshell/user/` | Notes, tasks, conversations and other local data |
| `~/.local/state/flash-impulse/` | Installer backups, saved display profiles and rebuild log |
| `~/.local/share/flash-impulse/` | Super Wallpaper library, Moon maps and logs |

Keep private state out of commits and issue reports. For a problem with a particular feature, include the action, expected result, actual result and the shortest reproduction you can find.

## For contributors

[Development and tests](../.github/CONTRIBUTING.md) · [Installer internals](../sdata/README.md) · [AI architecture](ai-architecture.md) · [Artwork and shaders](../brand/README.md) · [Project status](../ROADMAP.md)
