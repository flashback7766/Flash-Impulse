# Fedora package support

[Installation](../../docs/installation.md) · [Engine](../README.md) · [Arch comparison](../deps-info.md)

The Fedora path is best effort. The original packaging notes by [ririko6z](https://github.com/ririko6z) describe a Fedora Everything 44 x86-64 test. That historical result does not establish compatibility with every current shell and Qt change.

## Before installing

Review [feddeps.toml](feddeps.toml), the [dependency script](install-deps.sh) and the [uninstall script](uninstall-deps.sh). Run through the installer with a disposable system first. The scripts are sourced and expect the shared engine environment.

- The dependency step uses DNF, jq, yq, COPR and a local RPM repository. It can upgrade the system and change the Quickshell version lock.
- It downloads upstream RPMs to `~/.cache/illogical-impulse-repo` and uses `--nogpgcheck` for that local package group. Review and verify package sources before proceeding.
- Transaction IDs recorded in `user_data.yaml` are local installation state. Preserve them privately for reviewing potential DNF undo operations. An installer rollback restores selected config paths only.
- A preview skips transaction recording. Without yq, review the package groups in the TOML file directly.

## After deployment

Check `hyprctl configerrors` and `qs --private-check-compat`. Verify lock, authentication prompts, network actions and the [optional tools](../deps-info.md#check-optional-features). If the network details action opens an unavailable program, inspect **Settings → System → Default apps** and the `apps.network` setting in `~/.config/flash-impulse/config.json`. Use a command you have tested in your session.

When reporting a packaging issue, include the Fedora release, architecture and failing package group. [Historical Fedora notes](https://github.com/flashback7766/Flash-Impulse/blob/4c2b7989aaf1a804f11ec41c786f3e864721e037/sdata/dist-fedora/README.md).
