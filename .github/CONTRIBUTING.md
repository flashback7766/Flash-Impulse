# Contributing to Flash-Impulse

[Handbook](../docs/README.md) · [Project status](../ROADMAP.md) · [CI workflow](workflows/ci.yml)

Work in a checkout. The running desktop has a separate deployed copy. Installing on your regular account can replace complete configuration directories. Use the [installation guide](../docs/installation.md) and a disposable user or VM when testing deployment.

```bash
git clone --recurse-submodules https://github.com/flashback7766/Flash-Impulse.git
cd Flash-Impulse
git status --short
```

For an existing clone, use `git submodule update --init --recursive` to fetch the [shape library](../.gitmodules). Keep one logical change per commit, use an imperative subject and explain the reason. Discuss broad upstream imports before opening a PR. Separate personal defaults from functional fixes.

## Source map

| Area | Entry points |
| --- | --- |
| Session | [hyprland.lua](../dots/.config/hypr/hyprland.lua), [shipped Lua](../dots/.config/hypr/hyprland), [personal defaults](../dots/.config/hypr/custom) |
| Shell | [shell.qml](../dots/.config/quickshell/flash-impulse/shell.qml), [panel family](../dots/.config/quickshell/flash-impulse/panelFamilies/IllogicalImpulseFamily.qml), [modules](../dots/.config/quickshell/flash-impulse/modules/ii) |
| Settings | [Page registry](../dots/.config/quickshell/flash-impulse/settings.qml), [pages](../dots/.config/quickshell/flash-impulse/modules/settings/pages), [defaults](../dots/.config/quickshell/flash-impulse/modules/common/Config.qml), [state](../dots/.config/quickshell/flash-impulse/modules/common/Persistent.qml) |
| Rendering | [Design metrics](../brand/README.md#shell-styling), [background and shaders](../dots/.config/quickshell/flash-impulse/modules/ii/background) |
| Assistant | [Architecture and tests](../docs/ai-architecture.md), [orchestrator](../dots/.config/quickshell/flash-impulse/services/Ai.qml), [adapters](../dots/.config/quickshell/flash-impulse/services/ai) |
| Installation | [Wrapper](../install.sh), [setup CLI](../setup), [engine and dependency map](../sdata/README.md) |
| Translations | [Translation tools](../dots/.config/quickshell/flash-impulse/translations/tools/README.md) |
| Runtime helpers | [Shell scripts and Python](../dots/.config/quickshell/flash-impulse/scripts), [Python environment](../sdata/uv/README.md) |

## Working on the shell

- Use shared spacing, radii and semantic colors. Test narrow and wide layouts in both themes. Preserve keyboard focus, touch and mouse actions. Check rapid reversal of open and close animations.
- Lazily load large optional components with `Loader`. Keep placement on the loader. Use `FadeLoader` where opacity transitions do not change layout. Stop idle timers and frame updates when hidden. Avoid expensive effects for static content.
- Group related QML properties, use spaces around operators and prefer early returns or a small component over deep nesting.
- Keep lock and authentication paths intact. Test with mock actions first. While unlocked, use [component recovery or the supervisor](../docs/desktop-recovery.md#a-panel-is-missing) for deployed changes. A broad process kill can take down the lock screen and unrelated profiles.
- Verify model IDs and pricing against the provider's official documentation. Record the verification date in the commit. Update the [architecture reference](../docs/ai-architecture.md) for changes to strategies or review behavior.
- Update both handbook languages when changing UI actions, IPC or defaults. Keep screenshots free of private data. Exclude third-party APKs, extracted textures, credentials and personal state. Retain [third-party notices](../licenses/README.md).

## Local checks

Run from the repository root. See [ci.yml](workflows/ci.yml) for the exact package list and ShellCheck scope. The desktop tests need Python 3 with Pillow, tmux, jq, file, Lua 5.4 and Node.js. Use a regular user to include installer tests.

```bash
python3 -m unittest discover -s tests -v
lua5.4 tests/touchpad.lua
for test in tests/*.cjs; do TZ=America/New_York node "$test" || exit 1; done
shellcheck tests/notifications.sh tests/surfaces.sh install.sh sdata/lib/tui.sh \
  dots/.config/quickshell/flash-impulse/scripts/desktop/set-fps-limit.sh \
  dots/.config/hypr/hyprland/scripts/toggle_dropdown_terminal.sh
git diff --check
```

The QML gate uses **qmlcachegen**. Install Qt 6 declarative development tools, Qt Quick and Qt Test. Adjust the executable paths if your distribution places them elsewhere.

```bash
(
  set -eu
  compiler="$(find /usr/lib/qt6 -name qmlcachegen -type f -print -quit)"
  test -x "$compiler"
  out="$(mktemp -d)"
  trap 'rm -rf "$out"' EXIT
  while IFS= read -r -d '' file; do
    "$compiler" -o "$out/check.qmlc" "$file"
  done < <(find dots/.config/quickshell tests -name '*.qml' -print0)
  QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software /usr/lib/qt6/bin/qmltestrunner -input tests/
)
```

## Additional checks by change

| Change | Check |
| --- | --- |
| Handbook, settings or IPC | `python3 -m unittest discover -s tests -p 'test_documentation.py' -v` checks relative links, anchors, images, settings IDs and labels in both languages, plus IPC names and argument counts. Check external links and rendered tables separately. |
| Lock, gestures or panels | Run `bash tests/surfaces.sh` with Quickshell, Sway, D-Bus and wtype. It uses a headless compositor, mock actions and a temporary profile. |
| Notifications | Run `bash tests/notifications.sh`. Review the [harness](../tests/notifications.sh) for dependencies. |
| Wallpapers | Rebuild the matching [shader](../brand/README.md) and include its compiled file. Check lock, wake and unlock in both directions, on different scales and refresh rates. |
| Installer | Syntax-check changed Bash files individually. Run the [preview tests](../tests/test_install_preview.py). On a disposable system, check backup contents, restore a known file and verify unrelated files survive. |

Include the tests you ran, any missing coverage and clear reproduction steps in a PR. For UI changes, include before and after screenshots from a clean profile.
