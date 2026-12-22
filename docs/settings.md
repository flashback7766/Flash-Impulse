# Settings index

[Handbook](README.md) · [Русский](ru/settings.md) · [Desktop](desktop.md) · [Shortcuts](shortcuts.md)

Press **Super+I**. Use **Ctrl+F** or **Ctrl+K** to search by page name or keyword. Below 976 pixels wide, the navigation list moves into a drawer.

- **Alt+←** and **Alt+→** revisit pages you opened and restore the scroll position.
- **Ctrl+Tab** and **Ctrl+Shift+Tab** step through pages in menu order.
- To edit widgets, [right-click the wallpaper](widgets.md). For Wi-Fi and Bluetooth, press **Super+N**.

## Open a page directly

Use a page ID from the first column. The ID stays the same when you change languages. An unknown ID opens Home.

```bash
FLASH_IMPULSE_SETTINGS_PAGE=updates qs -p "$HOME/.config/quickshell/flash-impulse/settings.qml"
```

[Home](#home) · [Appearance](#appearance) · [Shell](#shell) · [System](#system) · [Services](#services) · [About](#about)

## Home

| ID | Page | What you can do |
| --- | --- | --- |
| `home` | Home | Choose a layout, switch theme or toggle [Game Mode](system.md#games-and-power). |

## Appearance

| ID | Page | What you can do |
| --- | --- | --- |
| `style` | Theme & color | Pick an accent, follow sunrise and sunset or set fixed hours. |
| `wallpaper` | Wallpaper | Choose a file, pair light and dark [wallpapers](lock-screen.md) or select a [Moon landing site](moon.md). |
| `fonts` | Fonts | Set different typefaces for numbers, titles, code and reading. |
| `colorgen` | Color generation | Choose which apps use colors generated from the wallpaper. |
| `desktopclock` | Desktop clock | Position the standalone clock or show it only while locked. For the movable clock, use the [widget editor](widgets.md). |
| `desktopweather` | Desktop weather | Position the standalone weather readout. Use Weather service for location and units. |

## Shell

| ID | Page | What you can do |
| --- | --- | --- |
| `bar` | Bar | Pick a [bar layout](desktop.md), position, corner style and automatic hiding. |
| `barmodules` | Bar contents | Show or hide modules and limit how much space they use. |
| `workspaces` | Workspaces | Adjust workspace count on the bar, labels and numbering. |
| `sidebars` | Sidebars | Choose the right panel, quick control columns and how long closed panels stay in memory. |
| `overview` | Overview & launcher | Choose what tapping Super opens and scale the workspace grid. |
| `notifications` | Notifications | Choose a monitor for popups and set their default timeout. |
| `osd` | On-screen display | Change how long volume and brightness indicators stay visible. |
| `lockscreen` | Lock screen | Center the password field, set the [AOD](lock-screen.md) delay and limit brightness. |
| `overlays` | Overlays | Set crosshair appearance and floating image opacity during click-through. |
| `screencapture` | Screen capture | Adjust suggested regions and labels in the [capture tool](system.md#screenshots-and-recordings). |
| `cheatsheet` | Cheat sheet | Pick symbols for Super, modifiers and function keys in the [shortcut sheet](shortcuts.md). |

## System

| ID | Page | What you can do |
| --- | --- | --- |
| `audio` | Audio | Tune the [equalizer](system.md#audio), stereo width and volume limits. |
| `battery` | Power & Battery | Select profiles for battery and AC. Charging and cooling options depend on the laptop. |
| `time` | Time & date | Set time and date formats, seconds and Pomodoro intervals. |
| `language` | Language | Switch the interface language or set the [translator](system.md#screen-translator) language pair. |
| `sounds` | Sounds | Choose a sound theme and which events play feedback. |
| `privacy` | Privacy & policies | Control access to the assistant and what to hide on work networks. |
| `displays` | Displays | Arrange screens and confirm [resolution, refresh rate and scale](desktop-recovery.md#monitors-and-power). |
| `idlepower` | Idle & power | Set lock, screen-off and sleep delays separately for battery and AC. |
| `nightlight` | Night light | Schedule a warmer screen and choose a color temperature in kelvins. |
| `input` | Input & scrolling | Tune shell scrolling separately for the wheel and touchpad. |
| `apps` | Default apps | Set the commands the shell uses for the terminal, task manager and other apps. |

## Services

| ID | Page | What you can do |
| --- | --- | --- |
| `ai` | AI | Configure the [assistant](../AI_SIDEBAR.md), system prompt, tools and MCP servers. |
| `search` | Search | Change [launcher](desktop.md#app-drawer) prefixes, matching and the delay before external queries. |
| `weatherservice` | Weather service | Choose a location, units and refresh interval. |
| `network` | Network | Set the HTTP User-Agent. For Wi-Fi connections, open **Super+N**. |
| `resources` | Resources | Choose the [sampling interval](system.md#resources) and how many readings the graphs keep. |
| `files` | Save paths | Choose folders for screenshots and recordings. |
| `musicrecognition` | Music recognition | Limit listening time and set how often to check for a match. |
| `updates` | Updates | Check packages or [update the dotfiles](installation.md#updates-from-settings). The OTA button can replace local files without a snapshot. |

## About

| ID | Page | What you can do |
| --- | --- | --- |
| `diagnostics` | Diagnostics | Check [session health](desktop-recovery.md), automatic display profiles and adaptive effects. |
| `advanced` | Advanced | Adjust title bars and startup handling of conflicting trays and notification daemons. |
| `about` | About | Check versions, open the handbook or report an issue. |
