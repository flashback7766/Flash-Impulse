#!/usr/bin/env bash
set -eu
directory=$(dirname -- "$0")
state=${XDG_STATE_HOME:-"$HOME/.local/state"}
venv=${FLASH_IMPULSE_VENV:-${ILLOGICAL_IMPULSE_VIRTUAL_ENV:-"$state/quickshell/.venv"}}
if [[ $venv == \~/* ]]; then
    venv="$HOME/${venv:2}"
fi
if [[ -x "$venv/bin/python" ]]; then
    exec "$venv/bin/python" "$directory/find_regions.py" "$@"
fi
exec python3 "$directory/find_regions.py" "$@"
