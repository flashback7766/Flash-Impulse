#!/usr/bin/env bash
# Give Hyprland the power key for this compositor's lifetime. The inhibitor
# must outlive shell restarts, but must not follow the user into another login.
set -eu
runtime="${XDG_RUNTIME_DIR:?}/hypr/${HYPRLAND_INSTANCE_SIGNATURE:?}"
exec 9>"$runtime/flash-power-key.lock"
flock -n 9 || exit 0

if read -r pid < "$runtime/hyprland.lock" && [[ "$pid" =~ ^[1-9][0-9]*$ ]] &&
    systemd-inhibit --no-ask-password --mode=block --what=handle-power-key \
        --who=Flash-Impulse --why="Power locks the screen into AOD" waitpid "$pid"; then
    exit 0
fi

notify-send -u critical -a Flash-Impulse 'Power key unavailable' \
    'The system may still shut down on Power. Use Super+Alt+L to lock into AOD.'
exit 1
