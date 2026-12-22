# Installation and backups

[Handbook](README.md) · [Русский](ru/installation.md) · [Recovery](desktop-recovery.md)

## Before you install

Use a regular account with Git, Bash, network access and permission to run `sudo`. The installer asks for elevation when needed. Use a spare account to try the full desktop without replacing another user's dotfiles. Package and service changes still affect the machine.

| Target | What to expect |
| --- | --- |
| Arch Linux, CachyOS | Primary targets. The installer builds [local packages](../sdata/dist-arch/README.md) and uses an AUR helper. |
| EndeavourOS and Arch-like systems | Same dependency route when detected. Check the reported group first. |
| Fedora, Gentoo | [Fedora](../sdata/dist-fedora/README.md) and [Gentoo](../sdata/dist-gentoo/README.md) have separate, best-effort dependency lists. |
| Other distributions | Detection can select the [experimental Nix route](../sdata/dist-nix/README.md). Review its Home Manager changes before proceeding. |

This checkout uses Hyprland's Lua configuration and Quickshell with private Qt APIs. An older distribution package may lack either. The [Arch build recipe](../sdata/dist-arch/flash-impulse-quickshell-git/PKGBUILD) pins the shell revision and applies two session-lock patches.

## Preview

```bash
git clone --recurse-submodules https://github.com/flashback7766/Flash-Impulse.git ~/Flash-Impulse
cd ~/Flash-Impulse
./install.sh doctor
./install.sh install --dry-run
```

`doctor` checks the distribution, commands and install marker. Missing `qs` or `hyprctl` is expected before a first install. The text report exits with code 4 for missing required commands. `claude` is optional. `./install.sh doctor --json` returns a report for scripts. Inspect its `tools` fields directly.

A preview walks the selected steps without applying them. It can still query the system and needs tools used by the distribution scripts. It cannot predict every package conflict or verify that your hardware will work.

## Backup coverage

> [!WARNING]
> Deployment uses `rsync --delete` for several managed directories, including **all of `~/.config/quickshell`** and `~/.config/hypr/hyprland`. Files absent from the checkout can disappear. Other Quickshell profiles need their own backup.

Before a real install, [install.sh](../install.sh) snapshots existing directories from a fixed list under `$HOME/.config/`.

- Desktop and terminals — `hypr`, `quickshell`, `fish`, `foot`, `kitty`
- Appearance — `fontconfig`, `matugen`, `Kvantum`, `qt5ct`, `qt6ct`, `gtk-3.0`, `gtk-4.0`

Each snapshot has a timestamp and a `MANIFEST` under `~/.local/state/flash-impulse/backups/` by default. Check that file before restoring. The list does **not** cover every file the engine can touch. Keep separate copies of important files, especially `~/.config/flash-impulse`, other app configs, `~/.local/state/quickshell`, wallpapers and data under `~/.local/share`. If you changed `XDG_CONFIG_HOME`, back up the actual location yourself.

## Install and sign in

1. Run `./install.sh` in a terminal. Use the arrow keys and **Space** to select components. Review the list before accepting.
2. **Keep my tweaks** preserves an existing `~/.config/hypr/custom`. **Start clean** moves it to `custom.pre-flash-impulse`. Save a previous copy of that directory first. A legacy `hyprland.conf` can become `hyprland.conf.old` so the Lua entry point can load.
3. Watch the terminal for confirmations and package errors. The dependency step can upgrade packages. The setup step can change groups such as `video`, `input` and `i2c`, enable Bluetooth and ydotool, and create a Python environment.
4. Sign out, then choose the ordinary **Hyprland** session without UWSM. Follow the welcome screens. **Super+I** opens Settings. **Super+Enter** starts a terminal.

Without an interactive terminal the wrapper selects all components and keeps custom configs. `./install.sh --yes` also skips the wizard and the engine's per-command questions. Package managers and `sudo` can still prompt. Check `./install.sh help install` for options.

If upgrading from `illogical-impulse`, preserve the old settings before deploying. Check `~/.config/flash-impulse/config.json` afterwards, including wallpaper paths containing `/quickshell/ii/`. Compare any remaining legacy files before copying missing settings. The shell name is now `flash-impulse`.

## Update

Run from the original checkout. Review worktree changes first. Save personal overrides under `~/.config/hypr/custom/` and keep a separate backup of the deployed files.

```bash
cd ~/Flash-Impulse
git status --short
./setup update --dry-run
```

Choose one route. The preview above describes the setup engine. The Settings button uses a different tool.

| Command | Effect |
| --- | --- |
| **Settings → Services → Updates → Run OTA Update** or `./dots-manager.sh update` | Pull pending commits from `origin/main` and overlay files from `dots/.config/` on the live config. Requires a clean checkout for a pending update. |
| `./setup update` | Fast-forward the current branch and deploy files. |
| `./setup update --packages` | Also run the dependency step. |
| `./setup update --skip-pull` | Deploy exactly what is checked out. Useful after reviewing a particular commit. |
| `git pull --ff-only` followed by `./install.sh` | Rerun the component wizard with a new timestamped snapshot. |

### Updates from Settings

The button launches [dots-manager.sh](../dots-manager.sh) in Kitty from `~/Flash-Impulse`. Run `./dots-manager.sh status` to fetch the remote status and check for local changes. The update excludes `hypr/custom/` and `hypr/monitors.lua`. It leaves extra files in place, but **matching files can be overwritten without a snapshot**. It skips packages, services and installer migrations. Check the on-screen log or `~/.local/state/flash-impulse/ota.log` for the exit code.

If the checkout is already up to date, OTA exits before copying files. If you pulled manually and want to deploy that checkout, review `./setup update --skip-pull --dry-run` before the real deployment. Its file rules are broader than OTA.

### Updates from setup

**The setup command has a different backup mechanism.** It can copy clashing files to `~/flash-impulse-original-dots-backup/`. Those copies do not appear as installer snapshots. The update preview uses your current checkout and does not fetch future changes.

If only the shell needs to pick up new files, use **Ctrl+Super+R** while unlocked. After library, group or session-environment changes, sign out and back in. If Qt changed, see [Qt recovery](desktop-recovery.md#qt-compatibility).

## Roll back

```bash
cd ~/Flash-Impulse
./install.sh backups
```

Choose a timestamp, inspect its `MANIFEST` and save newer work. Run `./install.sh rollback TIMESTAMP` with the printed ID. The command displays the paths and asks before **replacing whole directories**. Omitting the ID selects the last name in the backup directory. Use an explicit ID if you keep other files there.

Rollback restores the listed paths only. It leaves packages, services, group memberships, new paths outside the manifest and shell state alone. Sign out and back in after restoration. Treat `./setup uninstall` as a separate operation. Review its [removal steps](../sdata/subcmd-uninstall/0.run.sh) before using it on a shared installation.

## Next steps

[Configure the desktop](desktop.md) · [Connect an AI provider](../AI_SIDEBAR.md) · [Installer internals](../sdata/README.md)
