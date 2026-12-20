#!/usr/bin/env bash
# Persist the setting without signalling other games.
set -euo pipefail
[[ $# == 1 && $1 =~ ^[0-9]{1,5}$ ]] || exit 2
limit=$((10#$1))
dir=${XDG_CONFIG_HOME:-"$HOME/.config"}/MangoHud
mkdir -p -- "$dir"
file=$dir/MangoHud.conf
if [[ -f $file ]] && grep -Eq '^[[:space:]]*fps_limit[[:space:]]*=' "$file"; then
    sed --follow-symlinks -Ei "s/^[[:space:]]*fps_limit[[:space:]]*=.*/fps_limit=$limit/" "$file"
else
    # Preserve an existing final line even when the file has no trailing LF.
    if [[ -s $file && -n $(tail -c 1 -- "$file") ]]; then printf '\n' >> "$file"; fi
    printf 'fps_limit=%s\n' "$limit" >> "$file"
fi
