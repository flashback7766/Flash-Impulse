#!/usr/bin/env bash
# Optional session test. Requires Quickshell, sway, dbus-run-session and notify-send.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
cleanup() {
    if [[ -n ${pid:-} ]]; then kill "$pid" 2>/dev/null || true; wait "$pid" || true; fi
    rm -rf -- "$tmp"
}
trap cleanup EXIT
unset HYPRLAND_INSTANCE_SIGNATURE SWAYSOCK DISPLAY
export XDG_RUNTIME_DIR="$tmp" XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache" XDG_STATE_HOME="$tmp/state"
export WLR_BACKENDS=headless WLR_RENDERER=pixman WAYLAND_DISPLAY=wayland-1
export QT_QPA_PLATFORM=wayland LIBGL_ALWAYS_SOFTWARE=1 QS_NO_RELOAD_POPUP=1
mkdir -p "$tmp"/{state,config,cache}
cp -R dots/.config/quickshell/flash-impulse "$tmp/shell"
cp tests/notifications.qml "$tmp/shell/check.qml"
printf 'xwayland disable\noutput * resolution 1280x900\n' >"$tmp/sway.conf"
sway -c "$tmp/sway.conf" >"$tmp/sway.log" 2>&1 &
pid=$!
for ((i=0; i<100; i++)); do
    [[ -S "$tmp/$WAYLAND_DISPLAY" ]] && break
    sleep 0.05
done
[[ -S "$tmp/$WAYLAND_DISPLAY" ]] || { cat "$tmp/sway.log"; exit 1; }
if ! timeout 20s dbus-run-session -- qs --no-color -p "$tmp/shell/check.qml" >"$tmp/log" 2>&1 ||
    ! grep -q 'NOTIFICATIONS_PASS' "$tmp/log" ||
    grep -Eq 'NOTIFICATIONS_FAIL|Error:|Unable to assign|TypeError|ReferenceError|Binding loop' "$tmp/log"; then
    cat "$tmp/log"
    exit 1
fi
echo "Notification lifecycle passed"
