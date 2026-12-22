# Python environment

[Installer](../README.md) · [Dependencies](../deps-info.md) · [Recovery](../../docs/desktop-recovery.md#python-tools)

The [setup step](../subcmd-install/2.setups.sh) calls [install-python-packages](../lib/package-installers.sh). It creates a Python 3.12 environment with uv under `$XDG_STATE_HOME/quickshell/.venv` and installs [requirements.txt](requirements.txt). The default [Hyprland environment](../../dots/.config/hypr/hyprland/env.lua) points `FLASH_IMPULSE_VENV` at `~/.local/state/quickshell/.venv`. If you customize XDG paths, keep those two locations aligned. Restart the login session to load environment changes.

## Check or repair

Run these commands from the checkout root in Bash. Inspect the printed directory first. Use a path dedicated to Flash-Impulse. Installing the requirements changes packages inside that environment.

```bash
venv="${FLASH_IMPULSE_VENV:-${XDG_STATE_HOME:-$HOME/.local/state}/quickshell/.venv}"
printf '%s\n' "$venv"
```

If the path is correct and the environment is missing, create it with `uv venv --python 3.12 "$venv"`. Then install the locked dependencies and verify them.

```bash
uv pip install --python "$venv/bin/python" -r sdata/uv/requirements.txt
uv pip check --python "$venv/bin/python"
"$venv/bin/python" -c 'import PIL, cv2, google.auth, requests'
```

The [Nix route](../dist-nix/README.md) also uses [shell.nix](shell.nix). Native dependencies such as GObject introspection and Cairo need the appropriate development libraries from the distribution. The desktop terminal bridge uses the session's `python3`. Check Pillow there separately for inline graphics.

## Changing packages

1. Edit [requirements.in](requirements.in) for direct dependencies.
2. With Python 3.12 selected, run the command below from the checkout root.
3. Review the resolved versions and test the affected helper in a separate environment. Commit both files. Keep the environment itself out of version control.

```bash
(cd sdata/uv && uv pip compile requirements.in -o requirements.txt)
```

For a new helper, prefer invoking `"$FLASH_IMPULSE_VENV/bin/python"` with the script path and separate arguments. Check for a missing executable and return an actionable error. Avoid logging tokens, key contents and private file text. [Historical packaging discussion](https://github.com/end-4/dots-hyprland/issues/1017).
