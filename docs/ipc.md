# Quickshell IPC reference

[Handbook](README.md) · [Русский](ru/ipc.md) · [Recovery](desktop-recovery.md)

Run commands in the active Hyprland session as its user. Use **`qs -c flash-impulse ipc call TARGET METHOD [ARGS…]`**. Case matters. Each method in the tables is one alternative. Capitalized arguments stand for values you supply.

Start with these read-only queries. `ipc show` lists the handlers available in the running instance. Some appear only when the corresponding service is loaded.

```bash
qs -c flash-impulse ipc show
qs -c flash-impulse ipc call desktop status
qs -c flash-impulse ipc call lock mode
qs -c flash-impulse ipc call desktopWidgets layout
```

## Read state

| Target | Methods | Purpose |
| --- | --- | --- |
| `desktop` | `status` · `polkit` | Active effects profile and Polkit status. `polkit` returns `ready` or `fallback`. |
| `lock` | `status` · `mode` | `status` reports locked or unlocked. `mode` distinguishes `unlocked`, `lockscreen` and `aod`. |
| `desktopWidgets` | `status` · `layout` | Editor output name or `closed`. Layout is `independent` or `shared`. |
| `display` | `primary` | Default output from the monitor configuration, possibly empty. |
| `gamemode` | `status` | Effective state, `on` or `off`. |
| `search` | `status` | `closed`, `drawer` or `overview`. |
| `autoTheme` | `status` | May include geographic coordinates. Redact before sharing. |

## Panels and desktop

| Target | Methods | Purpose |
| --- | --- | --- |
| `bar`, `sidebarRight`, `mediaControls`, `cheatsheet`, `session` | `open` · `close` · `toggle` | Show, hide or toggle one surface. `session open` displays the session menu. |
| `sidebarLeft` | `open` · `close` · `toggle` · `providers` | Left sidebar or its AI provider manager. |
| `search` | `open` · `close` · `toggle` · `workspacesToggle` · `clipboardToggle` · `toggleReleaseInterrupt` | Launcher, overview and clipboard. The last method cancels a pending Super release. |
| `overlay` | `toggle` | Widget overlay. |
| `desktopWidgets` | `edit` · `cancel` · `sync OUTPUT` · `separate` | Edit on the focused display, cancel the draft, share a saved layout or return to per-screen layouts. |
| `wallpaperSelector` | `toggle` · `random` | Open or close the picker, or choose a random wallpaper. |
| `wallpapers` | `apply PATH` | Quote the absolute path as one argument. |
| `theme` | `toggleLightDark` · `switchTo MODE X Y` | Use `light`, `dark` or `auto`. Supply both origin coordinates, for example `dark -1 -1`. |
| `autoTheme` | `toggle` | Automatic theme switching. |
| `gamemode` | `on` · `off` · `toggle` | During auto detection, `off` pauses effects for the current game. |

## Media and capture

| Target | Methods | Purpose |
| --- | --- | --- |
| `brightness` | `increment` · `decrement` | Adjust display brightness. |
| `mpris` | `playPause` · `previous` · `next` · `pauseAll` | Control playback. |
| `osdVolume` | `trigger` · `toggle` · `hide` | Volume indicator. |
| `cliphistService` | `update` | Refresh clipboard history. |
| `region` | `screenshot` · `ocr` · `record` · `recordWithSound` · `search` · `recordingFinished` | Region tools. `search` can upload an image. `recordingFinished` is an internal notification. |
| `screenTranslator` | `translate` | [Cloud screen translation](system.md#screen-translator). Sends screen content online. |

## Lock, recovery and displays

| Target | Methods | Purpose |
| --- | --- | --- |
| `lock` | `activate` · `aod` · `wake` · `focus` · `prepare` | Lock, lock into AOD, wake or refocus. `prepare` is the manual fade handshake. Use `activate` for a direct lock. No unlock method. |
| `desktop` | `recover SECTION` · `restart` | [Reload a component](desktop-recovery.md) or request a supervised restart. Busy guards apply. |
| `display` | `profile ACTION` · `apply SPEC` · `keep` · `revert` | Saved profiles and display previews. See below before using. |

## Assistant

| Target | Methods | Purpose |
| --- | --- | --- |
| `ai` | `list` · `current` · `open ID` · `newChat` · `chats` · `settings` | List and current include private titles or previews. `open` takes a chat ID. A generation can block switching. |
| `ai` | `send MESSAGE` · `mode NAME` · `export_` | Send or queue text, run slash commands, change permissions or export the chat. A pending attachment may be included. |

Open the [AI sidebar](../AI_SIDEBAR.md) first if `ai` is missing. `ai send` can contact the provider and run tools under your current permission mode. Treat messages beginning with `/` as commands. Avoid passing secrets through arguments.

## Action examples

Run one line at a time. These **change** the UI.

```bash
qs -c flash-impulse ipc call sidebarRight toggle
qs -c flash-impulse ipc call desktop recover bar
qs -c flash-impulse ipc call sidebarLeft providers
```

- **Recovery** accepts `bar`, `sidebars`, `overview`, `wallpaper` or `notifications`. A response of `busy` means a lock, Polkit prompt or display confirmation is in progress. A restart requires the [supervisor](../dots/.config/hypr/hyprland/scripts/flash-shell.py).
- **Widget sharing** applies immediately with the editor closed. Use an output name from `hyprctl monitors`, for example `desktopWidgets sync eDP-1`. The result is `shared`, `busy` or `unavailable`. `desktopWidgets separate` restores individual layouts. [Layout details](widgets.md#multiple-monitors).
- **Display profiles** accept `save`, `forget` and `auto` for the connected outputs. `display apply` accepts base64-encoded JSON containing a monitor array, or an object with `monitors` and `primary`. A bare array preserves the current primary setting. Use [DisplayManager.qml](../dots/.config/quickshell/flash-impulse/services/DisplayManager.qml) for the exact schema. Prefer Settings for manual changes. `keep` confirms a preview, `revert` cancels it.
- **Scripts** should check both the process exit code and the returned text. `ok` can mean the request was queued. Query the resulting state before assuming completion.
