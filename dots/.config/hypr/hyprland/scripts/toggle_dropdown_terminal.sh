#!/usr/bin/env bash
set -eo pipefail

# Serialize cold starts. Kitty must not inherit the lock for its whole lifetime.
exec 9>"${XDG_RUNTIME_DIR:?}/flash-impulse-dropdown.lock"
flock -n 9 || exit 0

find_terminal() {
    hyprctl clients -j | jq -r 'first(.[] | select(.class == "dropdown-terminal" and .workspace.name == "special:dropdown") | .address) // empty'
}

address=$(find_terminal)
spawned=false
if [[ -z "$address" ]]; then
    spawned=true
    setsid kitty --class dropdown-terminal 9>&- </dev/null &>/dev/null &
    for ((i=0; i<60; i++)); do
        sleep 0.05
        address=$(find_terminal)
        [[ -n "$address" ]] && break
    done
    if [[ -z "$address" ]]; then
        echo "Dropdown terminal did not appear on special:dropdown" >&2
        exit 1
    fi
fi

visible=$(hyprctl monitors -j | jq -er 'first(.[] | select(.focused) | .specialWorkspace.name) // ""')
if [[ "$visible" != special:dropdown ]]; then
    hyprctl dispatch 'hl.dsp.workspace.toggle_special("dropdown")'
elif [[ "$spawned" == false ]]; then
    hyprctl dispatch 'hl.dsp.workspace.toggle_special("dropdown")'
    exit 0
fi
hyprctl dispatch "hl.dsp.focus({ window = \"address:$address\" })"
