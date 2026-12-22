# Installer internals

[Install and restore](../docs/installation.md) · [Русский](../docs/ru/installation.md) · [Dependency map](deps-info.md) · [Contributing](../.github/CONTRIBUTING.md)

Run commands from the checkout root as your regular user. The scripts inside `sdata/` are sourced by the engine and rely on its variables, flags and execution helpers.

## Entry points

| Command | Responsibility |
| --- | --- |
| [`./install.sh`](../install.sh) | Component wizard, backup snapshots, migration choices, installation report, rollback, CLI keyring records and doctor |
| [`./setup`](../setup) | Lower-level subcommands with per-step flags. Uses its own conflict backup mechanism. |
| [`./diagnose --desktop`](../diagnose) | Local desktop health report in JSON |

`./install.sh help install`, `./setup install --help` and `./setup update --help` describe different options. Use `./install.sh install --dry-run` for an installation preview and `./setup update --dry-run` for an update preview.

## Execution order

[engine.sh](lib/engine.sh) sources [paths](lib/environment-variables.sh), [execution helpers](lib/functions.sh), [package helpers](lib/package-installers.sh) and [distribution detection](lib/dist-determine.sh). Detection prefers a checkout-local `os-release` fixture if present. Remove test fixtures from the checkout before a real install.

1. The wrapper selects components using [tui.sh](lib/tui.sh), takes a [scoped snapshot](../docs/installation.md#backup-coverage) on a real install and requests the selected steps. The underlying CLI has a [separate greeting](subcmd-install/0.greeting.sh).
2. The [dependency router](subcmd-install/1.deps-router.sh) selects [Arch](dist-arch/README.md), [Fedora](dist-fedora/README.md), [Gentoo](dist-gentoo/README.md) or [experimental Nix](dist-nix/README.md). It can warn if a derived path trails the Arch recipes.
3. [Setup](subcmd-install/2.setups.sh) configures groups, services, desktop defaults and the [Python environment](uv/README.md).
4. [Deployment](subcmd-install/3.files.sh) chooses the [default file rules](subcmd-install/3.files-legacy.sh) or the experimental [YAML rules](subcmd-install/3.files-exp.yaml). Managed directories can use `rsync --delete`. The default rules leave an existing `hypr/custom` in place and exclude `fish/conf.d` during synchronization.
5. The [update command](subcmd-update/0.run.sh) normally fast-forwards and runs deployment. `--packages` also runs step 2 above. Review [uninstall](subcmd-uninstall/0.run.sh) separately before using it.

## Files and ownership

| Default location | Owner and purpose |
| --- | --- |
| `~/.config/flash-impulse/install.json` | Installer summary and selected components |
| `~/.config/flash-impulse/installed_true` and `installed_listfile` | Engine install marker and recorded paths |
| `~/.local/state/flash-impulse/backups/TIMESTAMP/MANIFEST` | Wrapper rollback list for that install |
| `~/flash-impulse-original-dots-backup/` | Clashing files saved by the engine. Override using `BACKUP_DIR`. Non-interactive engine backups skip an already existing backup directory. |

The wrapper's `secrets` and `doctor` commands inspect dedicated libsecret records. Configure the [AI sidebar](../AI_SIDEBAR.md#keys-and-disabled-buttons) in its provider editor.

## Changing the engine

Use `v` for a previewable step or command and `x` for a retryable command inside a step. Shell redirections and argument expansions happen before those helpers run. Guard them separately when they can change files. Check the [preview regression tests](../tests/test_install_preview.py) and run the installer in a disposable environment before changing package, backup or migration behavior.
