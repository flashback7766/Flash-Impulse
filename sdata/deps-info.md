# Dependency map

[Installer](README.md) · [Arch](dist-arch/README.md) · [Fedora](dist-fedora/README.md) · [Gentoo](dist-gentoo/README.md) · [Nix](dist-nix/README.md)

Use the linked recipes for exact names, versions and build requirements. This table maps a missing capability to its owner. The [Arch installer](dist-arch/install-deps.sh) selects the local packages.

| Package and recipe | Provides or pulls in |
| --- | --- |
| [flash-impulse-basic](dist-arch/flash-impulse-basic/PKGBUILD) | Core tools, jq, rsync, cliphist, tmux and Python Pillow |
| [flash-impulse-hyprland](dist-arch/flash-impulse-hyprland/PKGBUILD) | Hyprland, hyprsunset and Wayland clipboard tools |
| [flash-impulse-quickshell-git](dist-arch/flash-impulse-quickshell-git/PKGBUILD) | Pinned shell source, Qt dependencies, build tools and lock patches |
| [flash-impulse-audio](dist-arch/flash-impulse-audio/PKGBUILD) | PipeWire Pulse compatibility, WirePlumber, playerctl, mixer and visualizer |
| [flash-impulse-backlight](dist-arch/flash-impulse-backlight/PKGBUILD) | brightnessctl, ddcutil and geolocation service |
| [flash-impulse-fonts-themes](dist-arch/flash-impulse-fonts-themes/PKGBUILD) | Fonts, icon and widget themes, Kitty, fish, Starship and Matugen |
| [flash-impulse-kde](dist-arch/flash-impulse-kde/PKGBUILD) | Dolphin, Bluetooth and network components, Polkit and keyring integration |
| [flash-impulse-portal](dist-arch/flash-impulse-portal/PKGBUILD) | Desktop portal with KDE, GTK and Hyprland backends |
| [flash-impulse-python](dist-arch/flash-impulse-python/PKGBUILD) | uv, libsecret, GObject bindings and build dependencies |
| [flash-impulse-screencapture](dist-arch/flash-impulse-screencapture/PKGBUILD) | hyprshot, slurp, swappy, English Tesseract data and wf-recorder |
| [flash-impulse-toolkit](dist-arch/flash-impulse-toolkit/PKGBUILD) | UPower, wtype and ydotool |
| [flash-impulse-widgets](dist-arch/flash-impulse-widgets/PKGBUILD) | Launcher, idle and lock tools, picker, music recognition and calculator |
| [flash-impulse-bibata-modern-classic-bin](dist-arch/flash-impulse-bibata-modern-classic-bin/PKGBUILD) | Cursor theme |
| [flash-impulse-microtex-git](dist-arch/flash-impulse-microtex-git/PKGBUILD) | Math typesetting for rendered formulas |

## Check optional features

Run checks in the deployed user session. Availability of a binary alone does not establish device access or valid credentials.

| Feature | What to check |
| --- | --- |
| [Desktop terminal](../docs/widgets.md#terminal) | `command -v tmux` and `python3 -c 'import PIL'`. The bridge uses the session's Python 3. |
| Fastfetch widget | `fastfetch --version` |
| Audio effects | `wpctl status` and `command -v pw-cli` |
| External brightness | `command -v ddcutil`, DDC enabled on the monitor, device permissions |
| OCR and capture | `tesseract --list-langs`, `command -v wf-recorder` and optionally `command -v satty` |
| Translation, search and wallpaper scripts | [Python 3.12 environment and locked requirements](uv/README.md) |
| Assistant | [Provider settings](../AI_SIDEBAR.md), a working Secret Service and a compatible server or optional CLI |
| [Moon](../brand/README.md#moon) | `uv` and the matching user-supplied package for import. Orbit runs without it. |

To update a dependency, change the relevant recipe and review the other distribution manifests. Avoid keeping a second version list here. [Previous dependency notes](https://github.com/flashback7766/Flash-Impulse/blob/4c2b7989aaf1a804f11ec41c786f3e864721e037/sdata/deps-info.md) use historical package names.
