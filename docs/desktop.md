# Everyday desktop

[Handbook](README.md) · [Русский](ru/desktop.md) · [Shortcuts](shortcuts.md) · [Widgets](widgets.md)

Open Settings with **Super+I**. **Ctrl+F** or **Ctrl+K** focuses search. Search for a page or keyword in English or Russian. To change the interface language, open **System → Language**.

## Bar and right panel

Open **Shell → Bar** or **Shell → Sidebars**. Both pages offer the same presets.

| Preset | Horizontal bar | Right panel |
| --- | --- | --- |
| A · Floating | Three islands, with the clock in the center | Compact |
| B · Unified | One continuous bar with centered workspaces | Full height |

Mix the bar and panel independently with the selectors below the presets. Each selector also offers **Classic**. Your palette and workspace count stay in place. The vertical bar has its own layout.

| Floating layout | Unified layout |
| --- | --- |
| ![Three separate sections on a dark desktop](screenshots/desktop-dark.jpg) | ![Continuous bar on a light desktop](screenshots/desktop-light.jpg) |

- On the two layouts above, click the Flash-Impulse logo or the panel's pencil to switch layouts. To rearrange shortcuts, select two icons to swap them.
- Hover a workspace to reveal its number. Click or hold the active window title for maximize, fullscreen, floating, moving, pinning and closing. Press **Esc** to dismiss.
- Click the date for the calendar, tasks and timer. When the desktop clock is fully visible on the same monitor, the horizontal bar can hide the duplicate time. The date remains if the widget omits it. Change this in **Shell → Bar contents**.
- Hover the [resource meters](system.md#resources) for details. The adjacent chevron reveals tray icons and utilities. The power profile control depends on the profiles offered by the system.

<img src="screenshots/panel.jpg" width="410" alt="Compact panel with Wi-Fi, Bluetooth, night light and notifications">

**Super+N** opens the right panel. Expand Wi-Fi or Bluetooth with its arrow. Open the mixer to change the output or adjust individual streams. Under **Shell → Notifications**, choose a timeout and optionally restrict popups to one monitor. Use the exact output name from `hyprctl monitors`.

**Shell → Sidebars** also controls corner triggers and the delay before closed sidebars unload. A short delay releases memory sooner. Zero keeps both loaded. For the left panel, see the [AI guide](../AI_SIDEBAR.md).

## App drawer

![Application grid over the current wallpaper](screenshots/app-drawer.jpg)

1. Tap **Super** on the desired monitor. Search by name, desktop ID or keyword, including apps inside folders. Navigate with the arrows and launch with **Enter**.
2. Change pages by swiping, scrolling, clicking a dot or pressing **PgUp/PgDn**. **Esc** backs out one level. Tap **Super** during closing to return to the current page and query.
3. Drop an app on another to group them. Drop near an edge to reorder. Click the folder title to rename it. Right-click or hold an app for pinning, folder controls and actions from its desktop file.

Press **Ctrl+Space** or click the magnifier for the command palette. Try `=12*7`. The default prefixes select apps (`>`), actions (`/`), clipboard (`;`), emoji (`:`), math (`=`), shell commands (`$`) or web search (`?`). Review commands before running them. Configure search under **Services → Search**.

To restore compact search on **Super**, disable **Open the app drawer with Super** under **Shell → Overview & launcher**. **Super+Tab** still opens the workspace grid.

## Wallpaper and theme

Use **Ctrl+Super+T** or **Appearance → Wallpaper**. Choose a file or try the interactive [Orbit](lock-screen.md#orbit) and [Xiaomi Super Wallpaper](super-wallpapers.md) scenes. In **Theme & color**, choose a wallpaper-derived palette or supply an accent such as `#ff994d`. **Auto** calculates sunset and sunrise locally using your time zone or coordinates. A schedule sets fixed times and provides a fallback when coordinates are unavailable.

The settings app can open a specific page. Find more page IDs in the [settings index](settings.md).

```bash
FLASH_IMPULSE_SETTINGS_PAGE=wallpaper qs -p "$HOME/.config/quickshell/flash-impulse/settings.qml"
```
