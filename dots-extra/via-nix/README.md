# Nix configuration overrides

The [experimental Nix route](../../sdata/dist-nix/README.md) uses this [hypridle.conf](hypridle.conf) during [file deployment](../../sdata/subcmd-install/3.files-legacy.sh). It starts `swaylock` for its idle lock command. Verify that the chosen locker works in your user session before relying on idle and suspend.

The standard [Quickshell lock and AOD guide](../../docs/lock-screen.md) describes the built-in lock. Compare the [regular idle configuration](../../dots/.config/hypr/hypridle.conf) before changing locker or timer behavior.
