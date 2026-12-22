# Gentoo package support

[Installation](../../docs/installation.md) · [Engine](../README.md) · [Arch comparison](../deps-info.md)

The Gentoo path is best effort. The overlay and metapackages use inherited names such as `ii-dots` and `illogical-impulse-*`. Keep those names when tracing Portage actions. The deployed shell profile is `flash-impulse`.

## Review the package plan

The installer sources [install-deps.sh](install-deps.sh) and [import-local-pkgs.sh](import-local-pkgs.sh). Read them before any real deployment. They can enable repositories, change Portage configuration, sync repositories, update `@world` and live packages, replace local ebuilds and request `emerge --depclean`. Review proposed removals and use a disposable test system.

- Check [keywords](keywords), [USE flags](useflags) and [additional flags](additional-useflags) against your architecture and profile.
- Check the [Quickshell ebuilds](illogical-impulse-quickshell-git) against the [Arch patch set](../dist-arch/flash-impulse-quickshell-git). Verify compatibility with installed Qt and the Hyprland Lua configuration.
- Review service setup separately on OpenRC. The common installer can use systemd commands. A working login session needs a valid `XDG_RUNTIME_DIR`, user D-Bus and running PipeWire, PipeWire Pulse and WirePlumber for the audio features. The original OpenRC notes use elogind.

## Diagnose failures

For a blank session inspect `hyprctl configerrors`, `qs --private-check-compat` and the [desktop report](../../docs/desktop-recovery.md). For library errors compare the installed Hyprland, hyprgraphics, hyprutils, Qt and Quickshell builds. Resolve ownership and rebuild mismatches through Portage. Include the failing ebuild and relevant build log excerpt in a report.

Original Gentoo support by [jwihardi](https://github.com/jwihardi). [Historical port notes](https://github.com/flashback7766/Flash-Impulse/blob/4c2b7989aaf1a804f11ec41c786f3e864721e037/sdata/dist-gentoo/README.md).
