# Keyboard, mouse and gestures

[Handbook](README.md) · [Русский](ru/shortcuts.md) · [Desktop](desktop.md)

**Super** is the logo key. Tap it on its own or hold it as a modifier. **Alt+Shift** switches US and Russian layouts. Two bindings in a row are separated by a dot. **Super+Shift+B/P/N** means three shortcuts sharing the same modifiers.

## Desktop and apps

| Keys | Action |
| --- | --- |
| **Super** | Open the [app drawer](desktop.md#app-drawer) on release. Inside it, **Ctrl+Space** opens the command palette. |
| **Super+Tab** | Workspace overview |
| **Super+V · Super+.** | Clipboard history · emoji picker |
| **Super+A · Super+O** | Left sidebar. **Super+Alt+A** detaches it. The Copilot key (F23) opens AI. |
| **Super+N · Super+M** | Right panel · media controls |
| **Super+J · Super+G** | Show or hide the bar · toggle the overlay |
| **Super+I · Super+/** | Settings · shortcut sheet |
| **Super+Enter** | Regular terminal |
| **Super+Grave · Super+Ё** | Toggle the drop-down Kitty terminal with the key above Tab |
| **Super+E · Super+W** | File manager · browser |
| **Super+C · Super+X** | Code editor · text editor |
| **Ctrl+Super+V · Ctrl+Shift+Esc** | External volume mixer · task manager |
| **Ctrl+Super+T · Ctrl+Super+Alt+T** | Choose a wallpaper · random wallpaper |
| **Ctrl+Super+Shift+D** | Switch light and dark themes |
| **Super+Shift+Alt+/** | Reopen the welcome wizard |

## Windows and workspaces

| Keys | Action |
| --- | --- |
| **Super+←/→/↑/↓** | Focus a neighboring window. Add **Shift** to move the window. |
| **Super+1…0** | Switch within the current group of ten. **0** is the tenth. |
| **Super+Alt+1…0** | Send the window there and stay on the current workspace |
| **Ctrl+Super+←/→ · Super+PgUp/PgDn** | Previous or next workspace |
| **Super+Shift+PgUp/PgDn** | Move the window one workspace back or forward |
| **Super+Alt+S · Super+S** | Send to scratchpad · show or hide scratchpad |
| **Super+D · Super+F** | Maximize · fullscreen |
| **Super+Alt+Space · Super+P** | Toggle floating · keep a floating window across workspaces |
| **Super+Q** | Close the focused window |
| **Super+Alt+F1** | Pass shortcuts through to a VM. Repeat to restore them. |

## Capture and media

| Keys | Action |
| --- | --- |
| **Print · Ctrl+Print** | Copy the monitor image · also save it to Pictures/Screenshots |
| **Super+Shift+S · Super+Shift+C** | Capture a region · copy a color as hex |
| **Super+Shift+X** | Recognize text locally with Tesseract and copy it |
| **Super+Shift+T · Super+Shift+A** | [Cloud translation](system.md#screen-translator) · Google Lens. Both send image data online. |
| **Super+Shift+R · Super+Alt+R** | Record a region without audio. Repeat to stop. |
| **Ctrl+Alt+R · Super+Shift+Alt+R** | Record the screen silently · with output audio. Repeat to stop. |
| **Super+Shift+B/P/N** | Previous track · play or pause · next track |
| **Super+Shift+M · Super+Alt+M** | Mute output · mute microphone |

## Session

| Keys | Action |
| --- | --- |
| **Super+L · Super+Alt+L** | [Lock](lock-screen.md) · lock directly into AOD |
| **Super+Shift+L · Ctrl+Alt+Delete** | Suspend · show the session menu |
| **Ctrl+Super+R** | Request a [supervised shell restart](desktop-recovery.md) |

## Mouse and touchpad

Focus follows the pointer. Hold **Super** and drag with the left button to move a window or the right button to resize it. **Super+wheel** changes workspaces. Natural scrolling is enabled for the touchpad.

- Swipe horizontally with **three fingers** to switch workspaces.
- Pinch with **three fingers** to toggle fullscreen.
- Swipe up or down with **four fingers** to toggle the overview.

For a missing tap gesture, check the [libinput workaround](desktop-recovery.md#touchpad) before changing input settings.

## Change a shortcut

Check the [shipped bindings](../dots/.config/hypr/hyprland/keybinds.lua) and [personal examples](../dots/.config/hypr/custom/keybinds.lua) first. **Ctrl+Super+Alt+/** opens the personal file if you kept that binding. To add a shortcut, pick an unused key and put a line like this in `~/.config/hypr/custom/keybinds.lua`.

```lua
hl.bind("SUPER + ALT + F8", hl.dsp.exec_cmd("qs -c flash-impulse ipc call desktopWidgets edit"), { description = "Edit desktop widgets" })
```

After saving, run `hyprctl reload`, then `hyprctl configerrors`. Check `hyprctl binds` for duplicates. App commands come from [variables.lua](../dots/.config/hypr/hyprland/variables.lua) and your own `custom/variables.lua`.
