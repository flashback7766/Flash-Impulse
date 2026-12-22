# Project status and direction

[Project home](README.md) · [Handbook](docs/README.md) · [Contributing](.github/CONTRIBUTING.md) · [Issues](https://github.com/flashback7766/Flash-Impulse/issues)

Flash-Impulse is an independent fork of [dots-hyprland](https://github.com/end-4/dots-hyprland) with work from [better-ii-ai](https://github.com/flashback7766/Flash-Impulse/commit/2d6096ba7d0d360457b316cac4eb0321a83d43dd). This page describes the checkout. The [original plan and design rationale](https://github.com/flashback7766/Flash-Impulse/blob/4c2b7989aaf1a804f11ec41c786f3e864721e037/ROADMAP.md) remain available for historical context.

## Implemented

| Area | What is available | Where to start |
| --- | --- | --- |
| Session | Lua Hyprland config, personal overrides, focus follows pointer, gestures and a supervised Quickshell session | [Shortcuts](docs/shortcuts.md) · [Recovery](docs/desktop-recovery.md) |
| Shell | Independent bar and right-panel layouts, window actions, app folders, overview, notifications and settings search | [Desktop](docs/desktop.md) |
| Widgets | Per-output editor, layout sharing, adaptive widgets and a persistent tmux terminal | [Widgets](docs/widgets.md) |
| Lock and wallpapers | Pointer-aware password field, AOD, brightness restore, Orbit and the native Moon port | [Lock screen](docs/lock-screen.md) · [Moon](docs/moon.md) · [Artwork](brand/README.md) |
| Devices | Display profiles, recording, PipeWire equalizer, resource meters and automatic or manual Game Mode | [Audio and hardware](docs/system.md) |
| Assistant | Local and hosted providers, model catalog, Claude Code, parallel reads and local action review | [Assistant](AI_SIDEBAR.md) · [Architecture](docs/ai-architecture.md) |
| Installation | Component selection, scoped snapshots, rollback, previews and a separate update command | [Installation](docs/installation.md) · [Engine](sdata/README.md) |
| Verification | Python, Node, Lua, Qt Quick, ShellCheck, QML compilation, handbook link and IPC checks | [CI](.github/workflows/ci.yml) |

## Where contributions help

These are areas for testing and improvements. There is no release schedule attached.

- **Hardware coverage.** Check mixed scales and refresh rates, hotplug during a lock transition, DDC brightness restoration and different GPU drivers. Record the display topology and any missing readings.
- **Performance.** Measure idle memory and frame times under the same workload before and after a change. Include cold opening and reopening a sidebar, returning from fullscreen and interrupted transitions.
- **Installation.** Exercise a fresh install, update and rollback on disposable systems. Fedora, Gentoo and Nix have different dependency paths. Record distribution versions and any gaps versus Arch.
- **Provider compatibility.** Add sanitized fixtures for model catalogs, malformed event streams, cancellation and tool-call ordering. Keep credentials and conversation logs private.
- **Accessibility and localization.** Check keyboard navigation, touch targets, text clipping at large font sizes and long translations. Keep the English and Russian user guides aligned.

## Boundaries to keep visible

A green CI run does not exercise actual PAM, full package transactions, physical inputs or every monitor. Local Moon artwork requires an external package. AOD still uses display power. The terminal supports a subset of graphics protocols. The assistant's local checker cannot predict all effects of a command. Describe these constraints wherever a feature is presented.
