#!/usr/bin/env bash
# Optional QML integration test. Requires qs, sway, dbus-run-session, python3 and wtype.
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
export HOME="$tmp/home" XDG_DATA_HOME="$tmp/data"
export WLR_BACKENDS=headless WLR_RENDERER=pixman WAYLAND_DISPLAY=wayland-1
export QT_QPA_PLATFORM=wayland LIBGL_ALWAYS_SOFTWARE=1 QS_NO_RELOAD_POPUP=1
mkdir -p "$tmp"/{state,config,cache,home,data}
cp -R dots/.config/quickshell/flash-impulse "$tmp/shell"
cp tests/surfaces.qml "$tmp/shell/check.qml"
# The bar can load its assistant badge. Keep test runs off the desktop keyring.
echo 'import json; print(json.dumps({"status": "ok", "data": {}}))' > "$tmp/shell/scripts/keyring/storage.py"
mkdir "$tmp/fake"
for command in hyprctl loginctl systemctl pkill reboot fprintd-list notify-send; do
    ln -s /bin/false "$tmp/fake/$command"
done
export PATH="$tmp/fake:$PATH"
python3 - "$tmp/shell/modules/common" <<'PY'
from pathlib import Path
import sys, re
common = Path(sys.argv[1])
session = common / 'functions/Session.qml'
methods = re.findall(r'    function (\w+)\(', session.read_text())
session.write_text('pragma Singleton\nimport Quickshell\nSingleton {\n' + ''.join(
    '    function ' + name + '() { console.log("MOCK_ACTION ' + name + '") }\n'
    for name in methods) + '}\n')
lock = common / 'panels/lock/LockContext.qml'
source = lock.read_text()
cut = source.index('    function tryUnlock(')
assert 'PamContext {' not in source[:cut]
lock.write_text(source[:cut] + '''
    function tryUnlock() { console.error("SURFACES_FAIL unexpected auth") }
    function tryFingerUnlock() {}
    function stopFingerPam() {}
}
''')
PY
printf 'xwayland disable\noutput * resolution 1280x900\n' >"$tmp/sway.conf"
sway -c "$tmp/sway.conf" >"$tmp/sway.log" 2>&1 &
pid=$!
for ((i=0; i<100; i++)); do
    [[ -S "$tmp/$WAYLAND_DISPLAY" ]] && break
    sleep 0.05
done
[[ -S "$tmp/$WAYLAND_DISPLAY" ]] || { cat "$tmp/sway.log"; exit 1; }
timeout 15s dbus-run-session -- qs --no-color -p "$tmp/shell/check.qml" >"$tmp/log" 2>&1 &
shell_pid=$!
for ((i=0; i<180; i++)); do
    grep -q SESSION_READY "$tmp/log" && break
    kill -0 "$shell_pid" 2>/dev/null || break
    sleep 0.05
done
grep -q SESSION_READY "$tmp/log" || { cat "$tmp/log"; exit 1; }
# Shutdown -> Escape -> Shutdown -> default Cancel -> Shutdown -> confirm.
wtype -s 600 -k Right -k Down -k Return -s 330 -k Escape -s 250 -k Return \
    -s 330 -k Return -s 250 -k Return -s 330 -k Right -k Return
if ! wait "$shell_pid" || ! grep -q SURFACES_PASS "$tmp/log" ||
    [[ $(grep -c MOCK_ACTION "$tmp/log") != 1 ]] || ! grep -q 'MOCK_ACTION poweroff' "$tmp/log" ||
    grep -Eq 'SURFACES_FAIL|TypeError|ReferenceError|Unable to assign|Binding loop|ERROR:' "$tmp/log"; then
    cat "$tmp/log"
    exit 1
fi
echo "Bar motion, lock, OSD, overlay and session tests passed"
