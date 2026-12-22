# Lock screen, AOD and wallpapers

[Handbook](README.md) · [Русский](ru/lock-screen.md) · [Clock widget](widgets.md) · [IPC](ipc.md)

| Lock screen | Always-on display (AOD) |
| --- | --- |
| ![Centered password field and desktop clock](screenshots/lock-screen.jpg) | ![Clock and a dim eclipse on Orbit](screenshots/always-on.jpg) |

These controls use the built-in Quickshell lock. If you select **Use Hyprlock** in **Settings → Shell → Lock screen**, the external locker handles its own appearance and behavior.

## Lock and wake

| Action | Result |
| --- | --- |
| **Super+L** | Stay on the current workspace. With animations enabled, visible apps fade for **150 ms before the session locks**. Idle and suspend locks skip this fade. |
| **Super+Alt+L** or tap the **desktop clock widget** | Lock all displays directly into AOD. The bar clock and the physical power button keep their other functions. |
| Tap, deliberately move the pointer or start typing | Wake from AOD. The first password character counts. |
| **Enter** or the arrow next to the password | Submit the password. On systems with fingerprint authentication set up, a recognized print can also unlock directly from AOD. |
| **Esc** in an empty field | Return to AOD. |

Only one display shows the password field. It follows the pointer or the last touch without losing the text. All displays remain locked. **Password only** centers the field on an unblurred background and avoids an overlapping clock. Turn it off for account information, power controls and blur options. Check the security options for keyring unlock and password requirements on power actions.

## Always-on display

In **Shell → Lock screen**, adjust the automatic transition, delay, battery behavior and brightness limit. Fresh installs use **10 seconds after locking**, including on battery. This delay starts once locked. Set the idle lock, screen-off and suspend timers separately under **System → Idle & power**. AOD keeps the panel lit and uses power until the display turns off or the machine sleeps.

By default, supported backlights and detected DDC monitors are capped at **40%**. A screen already at 20% stays there. Waking restores the previous brightness unless something else adjusted it. Set the cap to 100% to leave brightness alone.

The lock screen uses the desktop clock's position and typography on each display. In AOD it moves toward the center, shows minutes and periodically shifts slightly. The lock surface draws its own scene without capturing app contents.

## Orbit

In **Appearance → Wallpaper**, pick a built-in wallpaper and enable **Interactive wallpaper**. Orbit moves between a dark eclipse, the lock scene and the desktop. When fingerprint authentication succeeds in AOD, Orbit transitions directly to the desktop. These transitions also run in Game Mode. The wallpaper settles between transitions. Custom images and videos take priority over the interactive scene.

## Moon

Moon uses local textures from your own copy of **Moon 2.6.563-08071126-ogl-fix1**, build `206000563`. The repository contains the renderer and importer. The APK and extracted artwork stay outside the repository. See the [import details and verification](../brand/README.md#moon).

Install `uv`, replace the example path, then run while unlocked. Save your work in open shell panels before restarting.

```bash
cd ~/Flash-Impulse
uv run --no-build brand/import_moon.py "/path/to/Moon.apk"
qs -c flash-impulse ipc call desktop restart
```

Select one of five landing sites in **Appearance → Wallpaper** with interactive wallpaper enabled. You can also switch in **Lock screen**. If the gallery only offers Orbit, check the import result under `~/.local/share/flash-impulse/moon/`. A `busy` restart response means you should finish any display confirmation or authentication dialog and retry while unlocked.

AOD estimates the lunar phase locally. Waking selects one of 15 viewing angles shared across displays. Unlocking turns toward the selected crater and descends. Unlocking straight from AOD skips the initial pullback. The desktop can be used during the approach.

## Check the state

```bash
qs -c flash-impulse ipc call lock mode
qs -c flash-impulse ipc call lock status
```

`mode` distinguishes `unlocked`, `lockscreen` and `aod`. Both locked views report `locked` through `status`. The `wake` action only shows the password field. Authentication is still required.
