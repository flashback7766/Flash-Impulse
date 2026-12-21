# Desktop recovery

## Controls

- **Super+N** toggles the right sidebar. **Super+Enter** opens the terminal. The supplied custom bindings use **Super+T** for Telegram.
- **Settings → Diagnostics** shows the last eight Hyprland reports, the current GPU, Qt compatibility, Polkit registration and potential duplicate shortcuts. Reports are classified by stack or log markers. A marker alone does not prove the cause.
- Restart the bar, sidebars, overview, wallpaper or notification popups independently. Reloading a panel can discard its open UI. The shell refuses these actions while the screen is locked, an authentication dialog is active or a display change awaits confirmation.
- **Ctrl+Super+R** asks the supervised shell to restart itself. It leaves other Quickshell configurations and settings windows alone.

## Power and displays

Battery mode disables blur and shadows. Feral GameMode, Steam game windows and the existing manual toggle can start the gaming profile. Returning to AC restores the configured effects unless a game is still active. Automatic changes do not edit the manual performance profile. Disable battery or Steam detection in Diagnostics.

Save a layout once for each set of attached displays. Matching uses the connector, make, model and serial when available. On reconnection the shell previews a different saved layout for 15 seconds. Escape or the timeout reloads the configured layout. The preview is temporary and does not overwrite monitors.lua. The regular Displays editor still saves confirmed changes there. Profiles are stored under `$XDG_STATE_HOME/flash-impulse/displays.json` (usually `~/.local/state/flash-impulse/displays.json`). Forget removes only the current combination.

### Fullscreen motion

If a fullscreen game reports a steady frame rate but camera turns look uneven, check `hyprctl getoption render:direct_scanout`. The supplied `custom/general.lua` disables direct scanout. An older local override can still enable it. On a tested 60 Hz AMD system with Sober, enabling it reduced display buffer changes to 30 per second. Restoring `direct_scanout = false` brought them back to about 60. This result depends on the driver, display and game.

### Screen recording

**Ctrl+Alt+R** toggles fullscreen recording. **Super+Shift+Alt+R** includes the default audio output. **Super+Shift+R** selects a region. Press a recording shortcut again to stop this session’s recording. Other instances of wf-recorder are independent.

Disconnecting the recorded display ends capture and saves the MP4 in the configured recordings folder. Removing a different display leaves it running. The selector uses global logical coordinates for video and output-local pixels for screenshots. Its content detection is optional.

## Session and Qt

Hyprland launches `hyprland/scripts/flash-shell.py` in the login session. The shell tries its own Polkit agent first. If it cannot register, the launcher starts the user service `hyprpolkitagent.service` when installed. Repeated failures stop automatic recovery after four failures in 90 seconds. Check `qs -c flash-impulse log` and restart the widgets once the fault is corrected.

The launcher checks Qt compatibility during the session. On a mismatch it builds the revision pinned in the Arch PKGBUILD, using a local Git mirror when available. It needs the build dependencies listed in that file, a compiler and Ninja. The repository is expected at `~/Flash-Impulse` or `$FLASH_IMPULSE_REPO`. The build log is in `~/.local/state/flash-impulse/rebuild.log`. A successful rebuild installs a binary in `~/.local/lib/flash-impulse` and links `qs` and `quickshell` under `~/.local/bin`. It refuses to replace unrelated user commands. Restart the widgets to load the new binary. To return to the distribution package, first check `/usr/bin/qs --private-check-compat`, then remove only the two links pointing to that local binary.

The pinned Quickshell build applies both session lock patches. One ignores invalid zero-sized output configurations. The other stops pending rendering before the compositor releases the lock. Rebuild with `~/.config/hypr/hyprland/scripts/rebuild-quickshell.sh` after updating those patches, then restart the shell while unlocked. The local build uses private Qt APIs and must match the installed Qt version.

On libinput 1.33.0, tap-to-click is suppressed for the lifetime of the affected compositor instance. After installing 1.33.1 or newer, log out and back in to pick up the fixed library. A configuration reload alone cannot replace a mapped shared library.

## Verification

Run `python3 -m unittest discover -s tests -v` and `lua tests/touchpad.lua` in the checkout. The tests use virtual monitor descriptions and a mock Hyprland configuration. They never alter live displays.
