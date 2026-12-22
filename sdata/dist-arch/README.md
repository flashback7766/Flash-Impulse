# Arch and CachyOS packages

[Installation](../../docs/installation.md) · [Recipe index](../deps-info.md) · [Engine](../README.md)

This is the primary dependency route. The [router](../subcmd-install/1.deps-router.sh) sources [install-deps.sh](install-deps.sh) inside the installer. The script expects a normal user, pacman and access to elevated package operations.

## What happens

- The dependency step can run a full system upgrade, adjust the install reason for historical dependencies and offer plasma-browser-integration. Review the commands and package changes.
- Detection reuses yay or paru when available. The fallback can bootstrap yay. The helper resolves dependencies. Local recipes are built with `makepkg` and installed with `pacman -U`.
- The `flash-impulse` group contains metapackages and packages that build or install actual software. Renamed packages carry compatibility metadata for `illogical-impulse-*`. The installer handles predecessor removal for local upgrades.
- The [Quickshell recipe](flash-impulse-quickshell-git/PKGBUILD) pins a revision and applies [zero-size](flash-impulse-quickshell-git/lock-zero-size.patch) and [render-lifetime](flash-impulse-quickshell-git/lock-render.patch) fixes for session locking. Keep it aligned with the [local rebuild helper](../../dots/.config/hypr/hyprland/scripts/rebuild-quickshell.sh).

## Maintenance

Use `pacman -Qg flash-impulse` to inspect installed group members. Check [Qt compatibility](../../docs/desktop-recovery.md#qt-compatibility) if a Qt update broke the shell. Review [uninstall-deps.sh](uninstall-deps.sh) before removing packages.

Keep generated packages, build directories and fetched source trees out of commits. Avoid `pkgver()` changes that rewrite tracked PKGBUILDs during a build. Review the corresponding Fedora, Gentoo and Nix paths for dependency changes.

The local packaging approach was introduced upstream by [Makrennel in PR 570](https://github.com/end-4/dots-hyprland/pull/570).
