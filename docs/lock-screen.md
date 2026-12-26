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

Select a built-in image under **Appearance → Wallpaper** and enable **Interactive wallpaper**. If you have imported scenes, pick **Orbit** in the gallery. A custom image or video takes priority.

Orbit moves between a dark eclipse, the lock scene and the desktop. When fingerprint authentication succeeds in AOD, the scene returns directly to the desktop. These transitions also run in Game Mode. The wallpaper settles between transitions.

## Super Wallpapers

Import [Earth, Mars, Saturn, Snow Mountain or Geometry](super-wallpapers.md) under **Wallpaper and clock**. A direct unlock from AOD skips the lock-screen stop. Wake the screen during a flight and the camera changes course from the current position.

## Moon

With the [Moon Super Wallpaper port](moon.md), waking the screen brings one of 15 lunar views into focus. Unlocking takes you to one of five landing sites. After authentication, Quickshell continues the camera motion on the desktop as you start working.

[See the flight and setup steps](moon.md) · [All six transitions](moon.md#take-a-flight) · [Camera and rendering](moon.md#inside-the-port)

## Check the state

```bash
qs -c flash-impulse ipc call lock mode
qs -c flash-impulse ipc call lock status
```

`mode` distinguishes `unlocked`, `lockscreen` and `aod`. Both locked views report `locked` through `status`. The `wake` action only shows the password field. Authentication is still required.
