<div align="center">

# Flash-Impulse

**A Hyprland desktop built on Quickshell — with an AI sidebar that can actually do things.**

Material 3 Expressive throughout, a shell that reads your hardware straight from sysfs,
and a chat panel that runs shell commands behind a three-tier safety review.

<img src="docs/screenshots/desktop-dark.jpg" width="100%" alt="Flash-Impulse desktop, dark theme">

</div>

By [flashback7766](https://github.com/flashback7766), built on
[better-ii-ai](https://github.com/flashback7766/better-ii-ai) and on the upstream desktop
credited at the bottom.

> **Status:** working desktop, AI stack integrated. See [ROADMAP.md](ROADMAP.md).

---

## Look

[Orbit](brand/) ships in light and dark editions at 5120 × 3200. Both use the
same geometry so the composition stays in place when the theme changes.
The renderer draws each edition at native resolution with dithered gradients.

| Light | Dark |
|---|---|
| <img src="docs/screenshots/desktop-light.jpg" alt="Light theme"> | <img src="docs/screenshots/desktop-dark.jpg" alt="Dark theme"> |

**Follow the sun.** Light while it is up, dark once it sets. The coordinates come from your
system timezone — a zone name is a city, and `zone1970.tab` ships that city's latitude and
longitude — so there is no network call, no API key and nothing to configure. Or set two
times yourself. Switching is edge-triggered: override the theme by hand at midnight and it
stays overridden until sunrise.

<div align="center">
<img src="docs/screenshots/settings-auto-theme.png" width="70%" alt="Auto theme settings">
</div>

## The AI sidebar

Open the assistant with **Super+A**. Press **Ctrl+M → Providers** to connect a
service, choose models from its catalogue, or paste a model ID. The picker searches
display names, provider names and API IDs. The **…** menu edits a display name
without changing requests or breaking favourites.

The 11 presets include [OpenCode Go](https://opencode.ai/docs/console/go/),
[Groq](https://console.groq.com/docs/models), [Mistral](https://docs.mistral.ai/api/endpoint/models),
Ollama, LM Studio and llama.cpp. Custom profiles support Chat Completions,
Responses, Anthropic Messages, Gemini and Ollama. With OpenCode Go, the catalogue
selects the API per model and lists supported reasoning levels. To rotate a
key, open the provider, paste the new value and select **Save key without
changing models**. If the keyring is unavailable, the sidebar can use a pasted
key for the current session. Unlock the keyring and retry to persist it.

**Auto** reviews supported actions locally. The small bundled classifier runs
on demand with Python. It needs no network, model server, GPU or API key. Your
chat provider may still charge for the conversation. See
[permissions and private reads](docs/ai-architecture.md#local-action-review)
before enabling tools.

<div align="center">
<img src="docs/screenshots/gifs/sidebar-ai-request.gif" width="100%" alt="AI sidebar asking a question, running a shell command, and answering">
</div>

**Claude Code as a backend.** The `Claude Code · *` models drive the local `claude` CLI
instead of the HTTP API, so your Claude **subscription** powers the sidebar — no API key,
Claude Code's own tool suite and permission system, and sessions that survive across
messages via `--resume`.

## Settings

Every option the shell has, in one place — thirty-odd pages of one topic each, grouped
into Appearance / Shell / System / Services, with a search field that flattens the whole
tree into a single result list. Nothing is left for the config file: the pages that used
to say "check config.json for the rest" no longer have a rest to point at.

<div align="center">
<img src="docs/screenshots/settings-dark.png" width="100%" alt="Settings, showing the navigation drawer and the Home page">
</div>

First run opens a wizard instead — language, look, layout, performance, privacy, one
screen at a time, with the step count in the corner.

### Desktop layout

Open **Settings → Shell → Bar** or **Sidebars**. Choose **A · Floating** for three
islands and a compact control panel, or **B · Unified** for a continuous bar with
centered workspaces and a full-height panel. The two selectors below the presets
let you mix layouts or restore **Classic** for either component. Switching keeps
your color scheme and workspace count. Horizontal layouts apply at the top and
bottom of the screen. The vertical bar keeps its existing layout.

Click the Flash-Impulse logo on either new bar or the pencil icon in the new
panel to switch layouts in place. Select two shortcut icons to swap their order.
Click the date for the calendar, tasks and timer. The arrows beside Wi-Fi and
Bluetooth expand device lists. The chevron beside the resource meters reveals
the tray and utility actions. Hover a workspace icon to see its number.

Click or long-press the active window title to maximize, enter fullscreen,
toggle floating, move the window to another workspace or close it. Floating
windows can also stay visible across workspaces. Press **Esc** to dismiss.

Horizontal bars hide the time when the desktop clock is fully visible on the
same monitor. Cover it with a window and the bar clock returns. The date stays
in the bar if the widget omits it. Change this in **Settings → Shell → Bar contents**.

### Audio effects

Open **Settings → System → Audio** or use the equalizer shortcut in the volume
mixer. Turn on **Audio effects**, pick a preset or tune ten bands from −12 to
+12 dB. Double-click a band or focus it and press **0** to reset it. Stereo
width ranges from mono at 0% through the original width at 100% to 160%.
The room effect is available in stereo.

Effects start disabled. They use PipeWire (`pw-cli`) and WirePlumber smart filters.
Applications routed directly to a device may bypass the filter. Switching
effects off removes the filter and keeps your device volume unchanged.

## App drawer

Tap **Super** to open the app grid on the active display. Start typing to
search by name, desktop ID or keyword, including apps inside folders.
Use the arrows and **Enter** to launch. Swipe, scroll, click a page dot or
use **Page Up / Page Down** to change pages. **Esc** steps back or closes.
The backdrop uses your selected wallpaper, including the live Moon scene.
Tap **Super** again during closing to resume the current page and search.

Drop an app onto another to make a folder, or near its edge to reorder.
Click a folder title to rename it. Right-click or long-press for pinning,
folder controls and actions supplied by the app.

**Ctrl+Space** or the magnifier opens the command palette. The configured
prefixes work while typing, including `=` for calculations. **Super+Tab**
keeps the workspace overview, **Super+V** opens clipboard history and
**Super+.** opens emoji. To use the compact search on Super, turn off
the app drawer in **Settings → Overview & launcher**.

## Lock screen and always-on display

**Super+L** stays on the current workspace. With animations enabled, visible
apps fade behind the wallpaper for 150 ms **before** the session locks.
Idle and suspend skip this delay. The lock surface draws its own scene
without capturing application contents.

Tap **Power** once or press **Super+Alt+L** to lock directly into AOD,
skipping both the fade and the idle timer. During the Hyprland session,
Flash-Impulse takes over the power key from systemd-logind. Lid and sleep
settings stay unchanged. If the key cannot be claimed, use **Super+Alt+L**
instead. The system's default power action may still apply.

**Password only** centers a single input on the clear wallpaper. The field
moves out of the way of a custom clock. Press **Enter** or click the arrow
that appears as you type. To bring back the account row, power controls and
wallpaper blur settings, turn off **Password only** in
**Settings → Shell → Lock screen**.

All displays lock together. The password field follows the pointer or the
last touch. You can finish typing on another screen without starting over.
Press **Esc** with an empty field to return to the always-on display (AOD).
A tap, deliberate pointer movement or typing wakes the lock screen. The
first password character counts. A successful fingerprint can unlock
directly from AOD on machines with fingerprint login configured.

Each monitor reuses its desktop clock position, size and typography. In AOD
the clock moves toward the center, uses minute precision and shifts slightly
over time. With **Interactive Orbit wallpaper** enabled, waking the screen
opens the eclipse and sweeps light around the rings. Unlocking brings
the foreground back over the sun. Direct unlock from AOD skips the
password panel. These transitions also play in Game Mode. The wallpaper
stays still during gameplay and in AOD. Custom images keep their own artwork.

For a lunar flyover, [import your own Moon package](brand/README.md#moon).
In **Settings → Appearance → Wallpaper**, enable **Interactive wallpaper**
and choose Orbit or one of five lunar landing sites. The same choices appear
in **Lock screen**. The Moon in AOD follows the approximate lunar phase.
Waking picks one of 15 views shared across your displays. When you unlock,
the camera pulls back briefly, turns and descends toward the selected crater.
Unlocking directly from AOD skips the pullback. You can use the desktop while
the camera lands.

Under **Settings → Shell → Lock screen**, change the 10-second delay,
disable automatic AOD or limit it to external power. By default AOD also
runs on battery. **AOD brightness limit** caps supported backlights and
detected DDC displays at 40%. Dimmer screens stay dim. Wake restores the
previous level unless another brightness change took over. Set the limit
to 100% to leave brightness alone.

AOD keeps the panel lit and still uses power. Existing
screen-off and suspend timers take precedence. These features use the
built-in Quickshell lock. External Hyprlock retains its own appearance.

For scripts, `qs -c flash-impulse ipc call lock mode` reports `unlocked`,
`lockscreen` or `aod`. The existing `lock status` reports `locked` in both
locked modes. `lock aod` locks or dims and `lock wake` shows the password field.

## Desktop widgets

Right-click or long-press empty wallpaper on the monitor you want to edit.
Choose a preset or toggle individual widgets. Drag a widget to move it, pull
its lower-right corner to resize it, or use × to remove it. Collapse the
gallery or move the toolbar to the opposite edge if it gets in the way.
Each monitor starts with its own layout, grid snapping, opacity and blur.

Open the monitor selector in the gallery and choose **Sync all displays**
to share this layout. **Done** applies edits on any screen to all connected
and future displays. Widgets scale to each usable area and keep their edge
anchors. Choose **All displays → Per display → Done** to restore the original
layouts. **Copy layout from** imports a saved layout into the current draft
without linking the displays. Terminal sessions stay separate.

Scripts can use `qs -c flash-impulse ipc call desktopWidgets sync eDP-1`
to start sharing from a connected display. Replace `sync eDP-1` with
`layout` to check the mode or `separate` to restore independent layouts.

Select a widget on the desktop or use its tune button in the gallery.
**Surface** controls the background, text and accent colors, corners, padding,
opacity and blur. Reset an individual slider to inherit the monitor setting.
**Text** includes a searchable font picker and live sample. Clock digits and
the date can use separate fonts. **Details** controls the content and layout
of each widget, including clock formats, resource graphs and media controls.
Use **Size** for precise position and dimensions. Widgets adapt to the space
available and keep their settings when removed and added again.

**Done** saves the layout. **Cancel** discards the draft.
Choose **Empty** and save to clear the board. The separate wallpaper clock and
weather settings still take priority when enabled. The player hides without a
media session unless **Show when idle** is on. The optional Fastfetch widget
uses the system `fastfetch` executable and six local modules. Its refresh
interval defaults to ten seconds. It pauses on lock and fullscreen.
Weather uses the shell’s existing location settings.

Notes are shared between outputs, saved locally as plain text
and hidden on the lock screen. Removing the note widget keeps its text.

**Terminal** starts your shell in a private tmux server per output when
you save the layout. Install `tmux` and Python 3 on existing installations.
Click inside to type. Drag to select, use Ctrl+Shift+C/V to copy and paste,
and scroll with the wheel or Shift+PageUp/PageDown. Confirm multiline paste
with the check mark. Right-click for clipboard actions. The terminal keeps
at least 35% background opacity. Other widgets can go down to 0%.
Blur samples only the static wallpaper behind a translucent widget.
Programs requesting mouse input receive clicks, drags, wheel events and
motion in SGR or legacy format. Hold Shift to select text locally or to
open the clipboard menu while an application uses the mouse.

Removing the widget, locking the screen or reloading Quickshell detaches the
view. Add it back on the same monitor to reconnect to running commands.
Run `exit` to end the shell and use the refresh button to start another.
Inline graphics require Pillow (`python-pillow` on Arch). The widget displays
direct Kitty RGB, RGBA and PNG transfers, inline iTerm2 files and Sixel.
Use direct transfer instead of file paths or shared memory. The viewer
does not implement capability replies, animation or pixel-perfect scrolling.
Images are transient and are cleared when the view detaches.

For a key binding use `qs -c flash-impulse ipc call desktopWidgets edit` on
an empty workspace. The same IPC target supports `status` and `cancel`.

## The rest of the shell

Nothing here just cuts in or out — every open, close and state change is a real animation,
timed to feel immediate rather than decorative.

<table>
<tr>
<td width="50%"><img src="docs/screenshots/gifs/sidebar-right.gif" alt="Right sidebar opening and closing"><br>
<sub><b>Right sidebar</b> — quick toggles, grouped notifications, calendar, to-do, timer,
volume mixer, Wi-Fi and Bluetooth pickers.</sub></td>
<td width="50%"><img src="docs/screenshots/gifs/launcher.gif" alt="Launcher, typing a query"><br>
<sub><b>Command palette & overview</b> — apps, commands, a calculator and web search in one field,
over a live workspace grid.</sub></td>
</tr>
<tr>
<td width="50%"><img src="docs/screenshots/gifs/session.gif" alt="Session menu opening and closing"><br>
<sub><b>Session menu</b> — the blur expands from the middle instead of the screen just
cutting to it, and the buttons cascade in behind it.</sub></td>
<td width="50%"><img src="docs/screenshots/welcome.png" alt="First-run wizard"><br>
<sub><b>First run</b> — a wizard, one decision per screen, with the step count in the
corner instead of one long scroll.</sub></td>
</tr>
</table>

<div align="center">
<img src="docs/screenshots/gifs/notification-popup.gif" width="70%" alt="A notification arriving, with the bell badge popping in on the bar">
<br><sub>A notification landing — the bell badge on the bar pops in with it rather than
appearing pre-formed.</sub>
</div>

**Real hardware readouts in the bar** — CPU (htop-style per-thread aggregate), temperature,
frequency, GPU load and temperature, VRAM, system power draw (and charge rate once you plug
in). All read straight from sysfs, with zero processes spawned on the polling path.

## Install

```bash
git clone https://github.com/flashback7766/Flash-Impulse
cd Flash-Impulse
./install.sh
```

Supported: Arch / CachyOS (tested), other pacman-based distros and Fedora (best effort).

Run bare on a terminal, that opens a wizard — pick components with the arrow keys and
space, decide what happens to an existing install, and see exactly what will change on a
review screen before anything is written. A timestamped backup of every config directory
the install can touch is taken first.

The wizard only covers *choosing*. Once you confirm, it tears down and the install runs on
the normal terminal, because package managers need to show their output and may stop on a
sudo prompt — there is no honest way to render that inside a managed screen.

Given a command or a flag, or with output redirected, it behaves like any other CLI
instead:

```bash
./install.sh -y                  # no wizard: install everything, keep custom configs
./install.sh doctor              # distro, tools, keys, install state (exit 4 if lacking)
./install.sh doctor --json       # same, machine-readable
./install.sh secrets set gemini  # store an API key in the system keyring
./install.sh backups             # list pre-install backups
./install.sh rollback            # restore the latest backup
./install.sh install --dry-run   # walk the whole flow, change nothing
./install.sh help install        # per-command help
```

Exit codes are meaningful: `0` ok, `1` failed, `2` bad usage, `3` cancelled, `4` missing
dependency. Colour follows whether stdout is a terminal, and `--color always|never|auto`
overrides that.

The whole thing is bash and ANSI with no dependencies — it has to run before the packages
it installs exist, so it cannot lean on `gum`, `dialog` or `whiptail` being present.

Power users can drive the underlying engine directly via `./setup` (inherited from
upstream, still fully functional).

RU layout is shipped by default — `us,ru` with Alt+Shift to toggle.

The shell runs as `qs -c flash-impulse` from `~/.config/quickshell/flash-impulse`, and
its settings live in `~/.config/flash-impulse/config.json`. An install predating those
names is migrated on upgrade — the settings directory entry by entry (nothing already in
the new location is overwritten), and absolute paths inside `config.json` repointed at
the new shell directory.

## AI quick start

Open the sidebar with **Super+A**. Select a configured model or add a provider.

| Command | Effect |
|---|---|
| **Ctrl+M** | models, providers, favourites, display names and model details |
| **Ctrl+K** | search conversations |
| **Ctrl+,** | change settings or clear temporary file permissions |
| **Shift+Tab** | cycle through Plan, Default, Auto and Yolo |
| `/model NAME` | switch model (`Ctrl+1..9` for quick switch) |
| `/key VALUE` | store the API key for the current provider |
| `/tool functions\|search\|none` | select tool mode |
| `/yolo on\|off` | auto-approve **all** AI shell commands (risky) |
| `/new`, `/clear`, `/save`, `/load` | chat management |

For the Claude Code models, install the [claude CLI](https://claude.com/claude-code) and log
in once — `./install.sh doctor` will tell you if anything is missing. Logs live in
`~/.local/share/flash-impulse/logs/`.

Read the [implementation guide](docs/ai-architecture.md) or the original [sidebar design notes](AI_SIDEBAR.md).

## Running on older hardware

```bash
~/.config/hypr/hyprland/scripts/performance-mode.sh on     # or off / toggle / status
```

Blur costs roughly `passes × radius × area`, so the profile drops it from 3 passes at radius
10 to 1 at 4 — still frosted, around an order of magnitude less fill rate. It also disables
window shadows (`render_power 10` is a very soft, very expensive falloff), shortens every
animation to 60% of its duration, and halves the resource polling rate. Layout, rounding,
spacing and colours are untouched.

The setting persists in `~/.config/hypr/custom/variables.lua` as `performanceMode`, so it
survives reloads and updates.

Worth knowing before blaming the shell for GPU load: at idle this desktop draws **0%** GPU.
Spikes come from whatever window is actively repainting (Electron apps are the usual
suspect) and from brief panel animations — not from the bar sitting there.

## Credits & license

- [end-4/dots-hyprland](https://github.com/end-4/dots-hyprland) — the illogical-impulse
  desktop this fork stands on. Огромное спасибо.
- [better-ii-ai](https://github.com/flashback7766/better-ii-ai) — the enhanced AI sidebar
  that got merged in.

GPL-3.0, same as upstream. See [LICENSE](LICENSE).


### Desktop diagnostics

Open **Settings → Diagnostics** for graphics and Qt checks, shortcut conflicts,
crash history, display profiles and individual panel recovery. Run
`./diagnose --desktop` for the local JSON report. See the
[recovery guide](docs/desktop-recovery.md) for details.
