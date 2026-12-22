# Audio, resources and screen capture

[Handbook](README.md) · [Русский](ru/system.md) · [Shortcuts](shortcuts.md) · [Recovery](desktop-recovery.md)

## Audio

Open **System → Audio** in Settings or select the equalizer in the volume mixer. Effects start disabled. Enable **Audio effects** and try a preset at a comfortable volume.

![Equalizer with ten bands, stereo width and room controls](screenshots/audio.png)

- Each band spans −12 to +12 dB. Double-click a band or focus it and press **0** to reset.
- Stereo width ranges from mono at 0% through the original signal at 100% to 160%. Room processing is available in stereo.
- Turning effects off removes the PipeWire filter and leaves device volume alone. **Limit volume changes** is a separate option.

If the sound stays the same, check `wpctl status` and `command -v pw-cli`. Effects use the PipeWire filter chain and WirePlumber smart filters. A stream routed directly to a device can bypass the effect. Try the default output. For missing media controls, check `playerctl -l` for an MPRIS player.

## Resources

Hover over the bar meters for details. A compact bar can omit fields when space is tight. The desktop [Resources widget](widgets.md) shows history.

| Reading | Interpretation |
| --- | --- |
| ETH / WIFI | Current interface traffic. The arrows indicate receive and send. Local transfers count too. |
| CPU | The bar adds logical CPU loads. Two fully busy threads can show **200%**. The desktop graph uses the share of the whole processor. |
| RAM / Swap | Physical memory and swap are separate. Hover for swap usage and zram details when available. |
| GPU / VRAM | GPU busy time is capped at 100%. VRAM measures memory use separately. Available clocks, temperatures and memory readings depend on driver support. |
| SoC | On integrated graphics this sensor can include the whole chip. Treat it separately from a discrete GPU's power reading. |

Set the polling interval and history length under **Services → Resources**. For example, 60 samples at 1,000 ms cover about one minute. A longer interval reduces sampling work. Change bar visibility under **Shell → Bar contents**.

## Games and power

**Home → Performance mode** reduces blur and shadows and shortens animations. **Game mode** has its own manual control and optional Feral GameMode and Steam window detection. A battery profile can also reduce effects.

To check the persistent performance setting, run `~/.config/hypr/hyprland/scripts/performance-mode.sh status`. The same script accepts `on`, `off` and `toggle`. Those actions write `performanceMode` to `~/.config/hypr/custom/variables.lua`. The [session profile](ipc.md#read-state) can differ while the game or battery policy is active.

- Turning Game Mode off during an automatically detected game pauses it for that game. Turning it on resumes it. When no game is detected, switching it on enables manual mode.
- To keep it off, disable both automatic triggers and the manual switch. Inspect the effective state with `qs -c flash-impulse ipc call gamemode status`.
- For uneven fullscreen motion, check [direct scanout](desktop-recovery.md#fullscreen-motion). For idle timers, open **System → Idle & power**. [AOD](lock-screen.md#always-on-display) has its own brightness limit.

## Screenshots and recordings

**Super+Shift+S** selects a region. **Shell → Screen capture** configures local region detection, selection padding and optional editing in `satty`. Under **Services → Save paths**, leaving the screenshot destination empty gives clipboard-only region captures. **Ctrl+Print** has a separate binding that saves a monitor screenshot as well as copying it.

| Shortcut | Recording |
| --- | --- |
| **Super+Shift+R** or **Super+Alt+R** | Region, silent |
| **Ctrl+Alt+R** | Full screen, silent |
| **Super+Shift+Alt+R** | Full screen with default audio output |

Press a recording shortcut again to finish the session's recording. Disconnecting the recorded screen ends capture and saves the MP4. Disconnecting a different output leaves it running. Independently started `wf-recorder` processes are separate.

## Screen translator

> [!IMPORTANT]
> **Super+Shift+T** sends a screenshot of the selected display to Google Cloud Vision and recognized text to Cloud Translation. Hide private windows first. For local text extraction use **Super+Shift+X** with Tesseract. **Super+Shift+A** sends the selection to Google Lens.

1. For an authorized Google Cloud project, review the [Vision](https://docs.cloud.google.com/vision/docs/setup) and [Translation](https://docs.cloud.google.com/translate/docs/setup) setup guides, enable the APIs and check billing. Calls can incur charges.
2. The overlay expects a service account JSON credential for that project. A Gemini key from the AI sidebar cannot fill this role. Follow [Google's key handling guide](https://docs.cloud.google.com/iam/docs/best-practices-for-managing-service-account-keys). Keep the file out of this repository, screenshots and chat. Skip the feature if your organization forbids service account keys.
3. Configure languages under **System → Language**. Automatic target language follows the interface. Unlock the desktop keyring. On a screen with no sensitive information press **Super+Shift+T**, select the key icon and paste the JSON into **Key input**. Confirm with the check mark. Remove any private clipboard history entry.
4. Close with **Esc** and retry on a harmless sample. For errors, check the project ID, API access, account permissions and the [Python environment](desktop-recovery.md#python-tools). The [credential loader](../dots/.config/quickshell/flash-impulse/services/GoogleCloud.qml) stores this entry separately inside the shell's keyring data.
