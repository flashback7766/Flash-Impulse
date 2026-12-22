# Experimental Nix dependency route

[Installation](../../docs/installation.md) · [Engine](../README.md) · [Nix-specific files](../../dots-extra/via-nix/README.md)

This route targets systems using Nix and Home Manager to obtain dependencies across distributions. It has separate package pins and a different idle configuration. Full desktop behavior, particularly authentication, GPU integration and service management, needs testing on the host distribution.

> [!WARNING]
> The [installer](install-deps.sh) can bootstrap Nix and Home Manager and run `home-manager switch --flake .#illogical_impulse`. This can replace the active Home Manager configuration. Preserve existing files and generations and test on a disposable system. The wrapper rollback only restores selected paths.

## How it is selected

[Distribution detection](../lib/dist-determine.sh) can select this route for Debian-like, SUSE-like and unrecognized systems. The lower-level `./setup install --via-nix` flag explicitly selects it. Check the detected group and read the scripts before proceeding.

## What to inspect

| Source | What it controls |
| --- | --- |
| [flake.nix](home-manager/flake.nix) and [flake.lock](home-manager/flake.lock) | Nixpkgs, Home Manager and Quickshell revisions |
| [home.nix](home-manager/home.nix) | Dependency selection and desktop integration |
| [quickshell.nix](home-manager/quickshell.nix) | Quickshell build and runtime dependencies |
| [shell.nix](../uv/shell.nix) | Python package installation environment |
| [File deployment](../subcmd-install/3.files-legacy.sh) | Dotfile synchronization and the `hypridle.conf` override |

The engine writes a temporary `username.nix` in the flake directory and uses Git to include it. Keep the checkout clean. Check available disk space and inodes. After installation, verify system PAM integration, lock and resume, graphics acceleration, portals, keyring and user services before relying on the session.

[Original design discussion](https://github.com/end-4/dots-hyprland/issues/1061) · [Historical experiments and caveats](https://github.com/flashback7766/Flash-Impulse/blob/4c2b7989aaf1a804f11ec41c786f3e864721e037/sdata/dist-nix/README.md)
