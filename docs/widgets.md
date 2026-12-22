# Desktop widgets and terminal

[Handbook](README.md) · [Русский](ru/widgets.md) · [Desktop](desktop.md) · [Lock screen](lock-screen.md)

Right-click or long-press empty wallpaper on the screen you want to edit. You can also run `qs -c flash-impulse ipc call desktopWidgets edit` on an empty workspace.

| Choose a layout | Edit one widget |
| --- | --- |
| ![Gallery of presets and nine widgets](screenshots/editor.jpg) | ![Clock settings and formatting options](screenshots/clock-options.jpg) |

## Arrange a desktop

1. Start with **Minimal** for a clock, **Everyday** for a clock, player and calendar, or **Dashboard** for seven widgets. Add the terminal and Fastfetch individually. **Empty** clears the draft.
2. Drag a widget to move it. Pull the lower-right handle to resize. Use **×** to remove it. Collapse the gallery or move the toolbar to the other edge if it covers your work.
3. Select a widget or use its tune button. Try a different size to see how the contents adapt.
4. **Done** saves, **Cancel** drops the layout changes. Removing a widget preserves its options for next time.

| Editor | Controls |
| --- | --- |
| Surface | Background, text and accent colors, corners, padding, opacity and blur. Reset a slider to use the screen setting. Blur samples the static wallpaper. |
| Text | Searchable fonts with a preview. The clock and date can use different fonts. |
| Details | Options specific to the widget, including date formats, graphs and player controls. |
| Size | Fine position and dimensions. Grid snapping is a layout setting. |

## What each widget does

| Widget | Tips |
| --- | --- |
| Clock | Outside the editor, **a single click or tap locks all displays into [AOD](lock-screen.md#always-on-display)**. Right-click or hold to edit. The bar clock keeps its own actions. |
| Weather | Set your location under **Services → Weather service**. |
| Media player | Uses a media session. Enable **Show when idle** to keep it visible between tracks or when the player is closed. |
| Calendar | Displays the month. The bar date also opens the calendar, tasks and timer. |
| Resources | CPU, RAM and GPU graphs. [How to read the meters](system.md#resources). |
| Battery | Shows charge and available power data. Readings depend on your hardware. |
| Notes | Shared across screens and hidden when locked. Text stays in `~/.local/state/quickshell/user/notes.txt` in plain text even if you remove the widget. |
| Fastfetch | Runs `fastfetch` for six local modules, every ten seconds by default. Refresh pauses on lock and fullscreen. |
| Terminal | Interactive shell on each display. See [controls](#terminal). |

If the board clock or weather is missing, check **Appearance → Desktop clock** and **Desktop weather**. The separate wallpaper widgets take precedence while enabled on the desktop.

## Multiple monitors

Each screen starts independent. To make a laptop layout appear on an external monitor, open the editor **on the laptop**, choose the display selector, then **Sync all displays → Done**. Changes on any screen now apply to current and future displays. The layout scales to the usable area and keeps edge anchors.

- **All displays → Per display → Done** restores the previous individual layouts.
- **Copy layout from** copies another layout into the current draft once. You can still cancel.
- [IPC](ipc.md) offers `desktopWidgets layout`, `sync` and `separate`. The latter two apply immediately with the editor closed.

## Terminal

The widget needs Python 3 and `tmux`. Add it and press **Done** to start a session. Click inside to type. Each output gets a separate private tmux server, even when sharing a layout. The terminal keeps a minimum **35% background opacity**. Other widgets can go down to 0%.

| Action | Input |
| --- | --- |
| Select, copy, paste | Drag, **Ctrl+Shift+C**, **Ctrl+Shift+V** or right-click. Review multiline input and confirm with the check mark. |
| Scroll | Wheel or **Shift+PgUp/PgDn** |
| Use the mouse in a TUI | Applications requesting mouse input get clicks, drags, wheel and motion in SGR or legacy format. Hold **Shift** for local selection or the clipboard menu. |
| Reconnect | Locking, removing the widget or reloading the shell detaches the view. Add it back on the same output to reconnect while the server is running. |
| End the shell | Run `exit`. Use **Restart** on the closed view for a new session. |

**Inline images** require Pillow (`python-pillow` on Arch). Supported input includes direct Kitty RGB, RGBA and PNG transfers, inline iTerm2 files and Sixel. File paths, shared memory, capability replies, animation and pixel-perfect scrolling are unsupported. Images disappear when the view detaches. For a separate drop-down Kitty window use **Super+Grave**.
