#!/usr/bin/env bash
# Optional QML integration test. Requires qs, sway, dbus-run-session, python3 and wtype.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
cleanup() {
    if [[ -n ${flows:-} ]]; then kill "$flows" 2>/dev/null || true; wait "$flows" || true; fi
    if [[ -n ${pid:-} ]]; then kill "$pid" 2>/dev/null || true; wait "$pid" || true; fi
    rm -rf -- "$tmp"
}
trap cleanup EXIT
# Opt in with a local pack:site from import_wallpaper.py --list. Resolve
# its source before switching to the isolated test home below.
library="${XDG_DATA_HOME:-$HOME/.local/share}/flash-impulse/wallpapers"
unset HYPRLAND_INSTANCE_SIGNATURE SWAYSOCK DISPLAY
export XDG_RUNTIME_DIR="$tmp" XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache" XDG_STATE_HOME="$tmp/state"
export HOME="$tmp/home" XDG_DATA_HOME="$tmp/data"
export WLR_BACKENDS=headless WLR_RENDERER=pixman WAYLAND_DISPLAY=wayland-1
export QT_QPA_PLATFORM=wayland LIBGL_ALWAYS_SOFTWARE=1 QS_NO_RELOAD_POPUP=1
# Opt in to the actual 3D renderer, still on private headless outputs.
if [[ -n ${FLASH_TEST_RENDER_NODE:-} ]]; then
    [[ -c "$FLASH_TEST_RENDER_NODE" ]] || { echo "Missing render node" >&2; exit 1; }
    unset LIBGL_ALWAYS_SOFTWARE
    export WLR_RENDERER=gles2 WLR_RENDER_DRM_DEVICE="$FLASH_TEST_RENDER_NODE"
fi
mkdir -p "$tmp"/{state,config,cache,home,data}
cp -R dots/.config/quickshell/flash-impulse "$tmp/shell"
cp tests/surfaces.qml "$tmp/shell/check.qml"
# The bar can load its assistant badge. Keep test runs off the desktop keyring.
echo 'import json; print(json.dumps({"status": "ok", "data": {}}))' > "$tmp/shell/scripts/keyring/storage.py"
mkdir "$tmp/fake"
for command in brightnessctl ddcutil hyprctl loginctl systemctl pkill reboot fprintd-list notify-send; do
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

# Exercise real layer-shell and session-lock protocol transitions exclusively on
# this private compositor. Do not register any unlock IPC endpoint.
[[ "$XDG_RUNTIME_DIR" == "$tmp" && -S "$tmp/$WAYLAND_DISPLAY" ]] || exit 1
kill -0 "$pid"
cp tests/launcher-lock.qml "$tmp/shell/flows.qml"
# A virtual backlight with the same 16-bit scale as the laptop panel.
rm "$tmp/fake/brightnessctl"
cat > "$tmp/fake/brightnessctl" <<'BACKLIGHT'
#!/bin/bash
set -eu
file="$XDG_RUNTIME_DIR/level"
case "${!#}" in
    g) cat "$file";;
    m) echo 65535;;
    -ml|-m) echo "fixture,backlight,$(cat "$file"),0%,65535";;
    *) [[ "$*" == "-c backlight -d fixture -q set "* ]] && echo "${!#}" > "$file";;
esac
BACKLIGHT
chmod +x "$tmp/fake/brightnessctl"
echo 65535 > "$tmp/level"
function expect_level() {
    for ((i=0; i<60; i++)); do
        if [[ $(cat "$tmp/level") == "$1" ]]; then return; fi
        sleep .03
    done
    cat "$tmp/flows.log"
    echo "Expected backlight $1, got $(cat "$tmp/level")" >&2
    exit 1
}
mkdir -p "$XDG_CONFIG_HOME/flash-impulse" "$XDG_DATA_HOME/applications"
printf '%s\n' '{"lock":{"launchOnStartup":false,"security":{"unlockKeyring":false},"aod":{"delay":5}},"launcher":{"pinnedApps":["fixture-decoy"]}}' > "$XDG_CONFIG_HOME/flash-impulse/config.json"
if [[ -n ${FLASH_TEST_WALLPAPER:-} ]]; then
    # Give the compositor just the selected pack and a private config.
    python3 - "$tmp" "$library" "$FLASH_TEST_WALLPAPER" <<'PY'
import json
from pathlib import Path
import re
import sys

tmp, source = map(Path, sys.argv[1:3])
choice = sys.argv[3]
if not re.fullmatch(r'(earth|mars|geometry|saturn|snowmountain)-[a-f0-9]{12}:[0-7]', choice):
    sys.exit("Expected FLASH_TEST_WALLPAPER=pack:site")
key = choice.split(':')[0]
library = tmp / 'data/flash-impulse/wallpapers'
library.mkdir(parents=True, exist_ok=True)
index = json.loads((source / 'library.json').read_text())
index['packs'] = [p for p in index['packs'] if p['key'] == key]
if not index['packs']:
    sys.exit(f"Pack {key} was not imported")
(library / 'library.json').write_text(json.dumps(index))
(library / key).symlink_to((source / key).resolve(strict=True), target_is_directory=True)
config = tmp / 'config/flash-impulse/config.json'
settings = json.loads(config.read_text())
settings['background'] = dict(interactive=True, superWallpaper=choice,
    wallpaperPath=str(tmp / 'shell/assets/images/default_wallpaper_dark.png'))
config.write_text(json.dumps(settings))
PY
fi
# If a reversal clears the search, Enter activates this harmless first
# tile instead of the keyword match below.
cat > "$XDG_DATA_HOME/applications/fixture-decoy.desktop" <<APP
[Desktop Entry]
Type=Application
Name=Empty query
Exec=/usr/bin/touch $tmp/wrong-app
APP
cat > "$XDG_DATA_HOME/applications/fixture.desktop" <<APP
[Desktop Entry]
Type=Application
Name=Drawer probe
Keywords=fixtkeyword;
Exec=/usr/bin/touch $tmp/launched
APP
# This file was already stripped of all PAM objects above.
python3 - "$tmp/shell/modules/common/panels/lock/LockContext.qml" <<'PY'
from pathlib import Path
import sys
lock = Path(sys.argv[1])
source = lock.read_text()
assert 'PamContext {' not in source
lock.write_text(source.replace('console.error("SURFACES_FAIL unexpected auth")',
    'if (currentText === "fixture") unlocked(targetAction); else clearText()'))
PY
timeout 90s dbus-run-session -- qs --no-color -p "$tmp/shell/flows.qml" >"$tmp/flows.log" 2>&1 &
flows=$!
function probe() { qs -p "$tmp/shell/flows.qml" ipc call "$@"; }
function expect_state() {
    local i
    for ((i=0; i<${4:-60}; i++)); do
        if [[ $(probe "$1" "$2" 2>/dev/null) == "$3" ]]; then return; fi
        kill -0 "$flows" 2>/dev/null || break
        sleep .04
    done
    cat "$tmp/flows.log"
    echo "Expected $1 $2 to return $3" >&2
    exit 1
}
expect_state search status closed
if [[ -n ${FLASH_TEST_WALLPAPER:-} ]]; then
    expect_state test wallpaper "$FLASH_TEST_WALLPAPER"
fi
probe search open
expect_state search status drawer
wtype -s 300 -d 12 'fixtkeyword' -s 150
# Reopen before the closing animation finishes. Do not drop the query.
probe test reverse
expect_state search status drawer
wtype -s 150 -k Return
expect_state search status closed
for ((i=0; i<50; i++)); do [[ -f "$tmp/launched" ]] && break; sleep .03; done
test ! -f "$tmp/wrong-app"
test -f "$tmp/launched"
probe search open
wtype -s 300 -d 15 '=2+2'
expect_state test calculation '=2+2'
probe lock activate
expect_state search status closed
expect_state lock mode lockscreen
expect_state desktopWidgets layout independent
expect_state desktopWidgets separate busy
[[ $(probe desktopWidgets sync HDMI-A-1) == busy ]]
expect_state test desktop covered
expect_state test departure finished
expect_state test windows absent
probe search open
expect_state search status closed
probe search workspacesToggle
expect_state search status closed
probe search clipboardToggle
expect_state search status closed
# Configured delay is 5 seconds. Give the compositor time to idle.
expect_state lock mode aod 160
expect_state lock status locked
expect_state test phase ambient
expect_level 26214
# Editing the shell while locked must not destroy the lock protocol object.
echo "// lock regression check" >> "$tmp/shell/flows.qml"
sleep .45
expect_state lock mode aod
expect_state test phase ambient
wtype -s 150 -d 20 bad -k Return
expect_state lock mode lockscreen
expect_state test phase awake
expect_level 65535
wtype -s 100 -d 15 partial
probe lock aod
expect_state lock mode lockscreen
wtype -s 100 -k Escape
probe lock aod
expect_state test phase ambient
expect_level 26214
echo 18200 > "$tmp/level"
# The first character after wake must not be discarded. A second lock
# request during the authenticated transition has to cancel the release.
wtype -s 150 -d 15 fixture -k Return
expect_state test phase finishing
expect_state test desktop preparing
expect_state test windows ready
probe lock activate
sleep .6
expect_state test windows absent
expect_state lock status locked
expect_state test desktop covered
wtype -s 160 -d 15 fixture -k Return
expect_state lock status unlocked
expect_level 18200
echo 65535 > "$tmp/level"
probe lock aod
expect_state test phase ambient
expect_level 26214
expect_state lock status locked
probe lock wake
expect_state test phase awake
wtype -s 160 -d 15 fixture -k Return
expect_state lock status unlocked
expect_state test desktop restored
expect_state test windows restored
expect_level 65535
# Super+L fades only manually. Its own deadline must also lock when the
# caller vanishes, and a system request must pre-empt that transition.
expect_state lock prepare fading 1
expect_state lock status locked
expect_state test manual finished
wtype -s 180 -d 15 fixture -k Return
expect_state lock status unlocked
expect_state test desktop restored
expect_state lock prepare fading 1
probe lock aod
expect_state lock mode aod
expect_state test phase ambient
expect_level 26214
probe lock wake
wtype -s 160 -d 15 fixture -k Return
expect_state lock status unlocked
expect_level 65535
probe search open
expect_state search status drawer
probe search close
expect_state search status closed

# Hot-unplug the output owning the password form during typing. Use only
# the IPC socket of our own headless compositor, even inside another Sway.
socket="$tmp/sway-ipc.$UID.$pid.sock"
test -S "$socket"
swaymsg -s "$socket" create_output >/dev/null
expect_state test screens HEADLESS-1,HEADLESS-2
probe lock activate
expect_state lock status locked
probe test pointAt HEADLESS-2
expect_state test form HEADLESS-2
wtype -s 260 -d 18 fix
swaymsg -s "$socket" output HEADLESS-2 disable >/dev/null
expect_state test screens HEADLESS-1
expect_state test form HEADLESS-1
expect_state lock status locked
wtype -s 260 -d 18 ture -k Return
expect_state lock status unlocked
expect_state test desktop restored
swaymsg -s "$socket" output HEADLESS-2 enable >/dev/null
expect_state test screens HEADLESS-1,HEADLESS-2

# Play the finite wallpaper transition in game mode while keeping in-game
# motion off. Turning off interactive wallpaper restores the normal rule.
probe test gameOrbit true
expect_state test motion orbit
# Exercise the desktop clock's actual lock path with both outputs attached.
probe desktopWidgets edit
expect_state desktopWidgets status HEADLESS-1
probe test tapClock
expect_state lock mode unlocked
probe desktopWidgets cancel
probe test tapClock
expect_state lock mode aod
expect_state test phase ambient
probe lock wake
expect_state test phase awake
wtype -s 160 -d 15 fixture -k Return
expect_state lock status unlocked
expect_state test desktop restored
expect_state test motion played
probe test gameOrbit false
expect_state test motion off
qs -p "$tmp/shell/flows.qml" kill >/dev/null
wait "$flows" || true
unset flows
if grep -Eq 'SURFACES_FAIL|TypeError|ReferenceError|Unable to assign|Binding loop|ERROR:' "$tmp/flows.log"; then
    cat "$tmp/flows.log"
    exit 1
fi
echo "Drawer input, lock, AOD wake, relock, unlock, monitor hotplug and ${FLASH_TEST_WALLPAPER:-Orbit} game mode tests passed"
