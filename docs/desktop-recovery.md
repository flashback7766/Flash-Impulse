# Diagnostics and recovery

[Handbook](README.md) · [Русский](ru/desktop-recovery.md) · [Rollback](installation.md#roll-back) · [IPC](ipc.md)

## Start here

**Super+Enter** opens a terminal. **Super+I → About → Diagnostics** shows the GPU, Qt compatibility, Polkit, conflicting shortcuts and up to eight recent Hyprland crash reports. Use the matching stack frames or log entries to narrow down the cause. Confirm it by reproducing the problem.

These commands read local state. Run them inside the affected Hyprland session. If Quickshell is down, IPC and log queries may fail. Continue to the desktop report.

```bash
cd ~/Flash-Impulse
hyprctl configerrors
qs -c flash-impulse list
qs -c flash-impulse ipc call desktop status
qs -c flash-impulse --no-color log -t 100
./diagnose --desktop
```

`./diagnose --desktop` prints JSON locally. The separate, unqualified `./diagnose` gathers more information and can offer an upload. Read and redact reports before sharing. Logs and crash files can include paths, commands, hardware IDs and personal information.

## A panel is missing

1. Try **Super+J** for the bar or **Super+N** for the right panel. Check whether only one monitor is affected.
2. In **Diagnostics → Restart a component**, choose the affected component. Alternatively run `qs -c flash-impulse ipc call desktop recover bar`. Replace `bar` with `sidebars`, `overview`, `wallpaper` or `notifications`. Save drafts first.
3. For a missing or unresponsive shell, **Ctrl+Super+R** requests a supervised restart. The equivalent command is `~/.config/hypr/hyprland/scripts/flash-shell.py restart`. It leaves other Quickshell profiles and Settings windows alone.
4. A `busy` response protects an active lock, authorization prompt or display confirmation. Finish that step first. Never kill a session lock to restart a panel.

The [launcher](../dots/.config/hypr/hyprland/scripts/flash-shell.py) starts in the Hyprland login session. It pauses automatic restart after four failures in 90 seconds. Fix the underlying error and request a restart. For missing authorization dialogs, check `qs -c flash-impulse ipc call desktop polkit`. With `fallback`, check `systemctl --user status hyprpolkitagent.service` if installed.

## Qt compatibility

Quickshell uses private Qt APIs. If the shell fails after a library update, inspect the binary and log first. The log may be absent on a fresh install.

```bash
command -v qs
qs --version
qs --private-check-compat
tail -n 60 ~/.local/state/flash-impulse/rebuild.log
```

The supervisor checks compatibility and can build the [pinned revision and lock patches](../sdata/dist-arch/flash-impulse-quickshell-git/PKGBUILD). It needs the listed build dependencies, a compiler, Ninja, the checkout at `~/Flash-Impulse` or `$FLASH_IMPULSE_REPO`, and either the cached revision or network access. Let an existing build finish. To rebuild manually after changing Qt or the lock patches, run the following in an unlocked session.

```bash
FLASH_BUILD_JOBS=2 ~/.config/hypr/hyprland/scripts/rebuild-quickshell.sh
```

This example uses two jobs. The default is four. A successful build installs `~/.local/lib/flash-impulse/quickshell` with `qs` and `quickshell` links in `~/.local/bin`. The script refuses to replace unrelated commands. Restart with **Ctrl+Super+R**. To return to the distribution binary, check `/usr/bin/qs --private-check-compat` and inspect both links with `readlink` before removing only links to the local build.

## Python tools

Check the environment if wallpaper processing, screen translation or Python helpers fail.

```bash
printf '%s\n' "$FLASH_IMPULSE_VENV"
test -x "$FLASH_IMPULSE_VENV/bin/python" && "$FLASH_IMPULSE_VENV/bin/python" -V
```

The shipped [env.lua](../dots/.config/hypr/hyprland/env.lua) sets `~/.local/state/quickshell/.venv`. Sign out and back in after an environment change. [Python setup](../sdata/uv/README.md) explains the installation and repair procedure.

## Monitors and power

Use **System → Displays** to configure a layout and confirm it. The editor writes `~/.config/hypr/monitors.lua`. In **Diagnostics → Display profiles**, save a layout for each combination of connected displays. Matching uses connectors, make, model and serial when available.

With automatic restoration on, reconnecting screens can start a **15-second preview**. Press **Esc** or let it time out to reload the configured layout. A temporary profile preview leaves `monitors.lua` untouched. **Forget layout** removes just the current combination from `~/.local/state/flash-impulse/displays.json`. [Widget synchronization](widgets.md#multiple-monitors) is separate.

On battery, **Diagnostics → Adaptive effects** can disable blur and shadows. AC restores the configured effects unless a game is still active. Check [Game Mode](system.md#games-and-power) if animations remain off.

## Touchpad

The [libinput guard](../dots/.config/hypr/hyprland/libinput.lua) suppresses tap-to-click on an affected libinput 1.33.0 compositor instance. After installing 1.33.1 or newer, sign out and back in to load the updated library. A configuration reload keeps the previous library mapped. See [gestures](shortcuts.md#mouse-and-touchpad).

## Fullscreen motion

If the FPS counter is steady but camera motion stutters, compare fullscreen and windowed behavior. Inspect `hyprctl getoption render:direct_scanout` and your `custom/general.lua`. The [shipped override](../dots/.config/hypr/custom/general.lua) disables direct scanout. One 60 Hz AMD system running Sober showed about 30 display buffer changes per second with direct scanout and about 60 with it off. Results depend on hardware and workload.

For interrupted captures, see [recording behavior](system.md#screenshots-and-recordings). For a reproducible defect, include the commit, relevant versions, steps and a redacted error in an [issue](https://github.com/flashback7766/Flash-Impulse/issues).
