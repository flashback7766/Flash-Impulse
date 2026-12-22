pragma ComponentBehavior: Bound
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: root

    required property Component lockSurface
    property alias context: lockContext
    readonly property bool secured: lock.locked && lock.secure
    property bool leaving: false
    property real exitProgress: 0
    readonly property int exitDuration: WallpaperSource.lockMs(GlobalStates.ambientDisplay ? 610 : 450)
    readonly property bool canRest: GlobalStates.screenLocked && !lockContext.unlockInProgress
        && !lockContext.currentText.length && lockContext.targetAction === LockContext.ActionEnum.Unlock
    readonly property bool autoAmbient: Config.options.lock.aod.enable
        && (Config.options.lock.aod.onBattery || !Battery.available || !Battery.onBatteryPower)

    // Replacing the shell while it owns ext-session-lock destroys the old
    // protocol object. Keep the renderer alive until authentication completes.
    // Binding restores the previous watch setting as soon as the lock is gone.
    Binding {
        target: Quickshell
        property: "watchFiles"
        when: GlobalStates.screenLocked || root.preparing
        value: false
    }

    Binding {
        target: GlobalStates
        property: "desktopSuspended"
        value: GlobalStates.screenLocked && lock.locked && lock.secure && !root.leaving
    }

    // AOD dimming is independent of the brightness slider, OSD and
    // hypridle's saved level. Never write while the protocol is pending.
    readonly property int brightnessLimit: Math.max(1, Math.min(100, Config.options.lock.aod.brightness))
    readonly property bool dimDisplay: secured && GlobalStates.ambientDisplay && !leaving && brightnessLimit < 100
    onDimDisplayChanged: {
        if (dimDisplay) settleBrightness.restart()
        else {
            settleBrightness.stop()
            backlight.stdinEnabled = false
        }
    }
    Timer {
        id: settleBrightness
        // Skip a brief AOD visit and align the ramp with the darkening sky.
        interval: WallpaperSource.lockMs(250)
        onTriggered: {
            if (!root.dimDisplay || backlight.running) return
            const buses = Brightness.monitors.filter(m => m.isDdc && m.ready).map(m => m.busNum)
            backlight.command = ["/usr/bin/python3", "-I", "-S",
                Quickshell.shellPath("scripts/desktop/aod_brightness.py"), String(root.brightnessLimit), ...buses]
            backlight.stdinEnabled = true
            backlight.running = true
        }
    }
    Process {
        id: backlight
        // A rapid re-entry can arrive while a previous restore is in flight.
        // Serialize ownership and never retry a failed/missing device in a loop.
        onExited: if (root.dimDisplay && !stdinEnabled) settleBrightness.restart()
    }

    // One idle timer for the session. Input on any output wakes every surface.
    Timer {
        id: ambientTimer
        interval: Math.max(5, Math.min(600, Config.options.lock.aod.delay)) * 1000
        running: root.autoAmbient && root.canRest && !GlobalStates.ambientDisplay
        onTriggered: root.rest()
    }
    function rest() {
        if (!canRest) return
        GlobalStates.ambientDisplay = true
    }
    function wake() {
        if (!GlobalStates.screenLocked || leaving) return
        if (GlobalStates.ambientDisplay) {
            GlobalStates.ambientDisplay = false
            lockContext.shouldReFocus()
        }
        if (ambientTimer.running) ambientTimer.restart()
    }

    property Component sessionLockSurface: WlSessionLockSurface {
        id: sessionLockSurface
        // The compositor can map a surface before its QML children are ready.
        // Keep that first frame opaque, also on hotplug or a failed wallpaper.
        color: "black"
        Loader {
            // A protocol surface is tied to its original output. On unplug
            // Qt can briefly report the surviving screen on the old window.
            readonly property string liveName: sessionLockSurface.screen?.name ?? ""
            property string outputName: ""
            onLiveNameChanged: if (!outputName && liveName) outputName = liveName
            Component.onCompleted: if (!outputName) outputName = liveName
            // Only the compositor ends this surface. Removing its content
            // when the flag changes can present a blank last frame.
            anchors.fill: parent
            sourceComponent: root.lockSurface
        }
    }

    Process {
        id: unlockKeyringProc
        onExited: (exitCode, exitStatus) => {
            KeyringStorage.fetchKeyringData();
        }
    }
    function unlockKeyring() {
        unlockKeyringProc.exec({
            environment: ({
                "UNLOCK_PASSWORD": lockContext.currentText
            }),
            command: ["bash", "-c", Quickshell.shellPath("scripts/keyring/unlock.sh")]
        })
    }

    // This stores all the information shared between the lock surfaces on each screen.
    // https://github.com/quickshell-mirror/quickshell-examples/tree/master/lockscreen
    LockContext {
        id: lockContext

        Connections {
            target: GlobalStates
            function onAmbientLockRequested() { root.lock(true) }
            function onScreenLockedChanged() {
                if (GlobalStates.screenLocked) GlobalStates.screenUnlockFailed = false
                else root.cancelExit()
                lockContext.reset()
            }
        }

        onUnlocked: (targetAction) => {
            if (root.leaving || !GlobalStates.screenLocked || !lock.locked) return
            // Power requests can be refused by logind. Leave the lock ready
            // for another attempt, without retaining a password or action.
            if (targetAction !== LockContext.ActionEnum.Unlock) {
                lockContext.clearText();
                lockContext.resetTargetAction();
                lockContext.unlockInProgress = false;
                lockContext.alsoInhibitIdle = false;
                lockContext.resetClearTimer();
            }
            if (targetAction == LockContext.ActionEnum.Poweroff) {
                Session.poweroff();
                return;
            } else if (targetAction == LockContext.ActionEnum.Reboot) {
                Session.reboot();
                return;
            }

            if (targetAction !== LockContext.ActionEnum.Unlock) return

            // Unlock the keyring if configured to do so
            if (Config.options.lock.security.unlockKeyring) root.unlockKeyring(); // Async
            else KeyringStorage.fetchKeyringData()

            // The entire authentication transition runs on the secured
            // surface. A desktop fade may prepare underneath it now.
            root.leaving = true
            lockContext.unlockInProgress = true
            lockContext.clearText()
            lockContext.stopFingerPam()
            if (WallpaperSource.animateLock && lock.secure) prepareExit.restart()
            else root.finishExit()
        }
    }

    // Let the compositor configure newly mapped surfaces before the
    // animation clock starts. A second lock cancels both phases.
    Timer {
        id: prepareExit
        interval: 20
        onTriggered: if (root.leaving && GlobalStates.screenLocked && lock.locked) authenticatedExit.start()
    }
    NumberAnimation {
        id: authenticatedExit
        target: root
        property: "exitProgress"
        from: 0
        to: 1
        duration: root.exitDuration
        easing.type: Easing.Linear
        onFinished: root.finishExit()
    }

    function cancelExit() {
        prepareExit.stop()
        leaving = false
        authenticatedExit.stop()
        exitProgress = 0
        lockContext.alsoInhibitIdle = false
    }

    function finishExit() {
        if (!leaving || !GlobalStates.screenLocked || !lock.locked) return
        const inhibit = lockContext.alsoInhibitIdle
        GlobalStates.screenLocked = false
        if (inhibit) Idle.toggleInhibit(true)
    }

    WlSessionLock {
        id: lock
        locked: GlobalStates.screenLocked
        surface: root.sessionLockSurface

        // The compositor can take the lock away behind this flag's back:
        // another lock client taking over under session-lock restore, or the
        // session ending. The flag used to stay true forever — the fingerprint
        // listener kept spinning while the desktop was in use, and the next
        // lock did nothing because the flag already claimed the screen was
        // locked. The compositor is the truth here; the flag follows it.
        onLockStateChanged: GlobalStates.screenLocked = lock.locked

        Component.onCompleted: {
            // A reload or a lost race can leave the flag claiming a lock the
            // compositor does not have — the desktop keeps working while every
            // lock answers "already locked". On load the compositor is the
            // truth, once, and the flag falls in line.
            GlobalStates.screenLocked = lock.locked;
        }
    }

    Timer {
        // Hyprland has been seen to take the keyboard away from a fresh lock
        // surface; the wake path asks for it back through lockFocus. A manual
        // lock used to rely on luck, so it asks once more after the surface
        // has had a beat to exist.
        id: focusRetryTimer
        interval: 150
        repeat: false
        onTriggered: lockContext.shouldReFocus()
    }

    // Only the interactive Super+L binding asks for a pre-lock frame.
    // The caller independently sends the regular logind request after
    // 150 ms. Keep a local deadline in case that caller disappears.
    property bool preparing: false
    signal manualRequested()
    Timer {
        interval: 180
        running: root.preparing && !GlobalStates.screenLocked
        onTriggered: root.lock()
    }

    function lock(ambient = false) {
        if (GlobalStates.screenLocked) {
            // A fresh lock request (including suspend) invalidates an
            // authenticated transition that has not finished yet.
            if (leaving) {
                cancelExit()
                lockContext.reset()
            }
            if (ambient) rest()
            else wake()
            return
        }
        if (Config.options.lock.useHyprlock) {
            Quickshell.execDetached(["bash", "-c", "pidof hyprlock || hyprlock"]);
            return;
        }
        GlobalStates.ambientDisplay = ambient
        GlobalStates.screenLocked = true
        if (!GlobalStates.screenLocked) GlobalStates.ambientDisplay = false
        focusRetryTimer.restart()
    }

    IpcHandler {
        target: "lock"

        function prepare(): string {
            if (GlobalStates.screenLocked || root.preparing || !WallpaperSource.animateLock || Config.options.lock.useHyprlock)
                return "now"
            root.manualRequested()
            return root.preparing ? "fading" : "now"
        }
        function activate(): void {
            root.lock();
        }
        function focus(): void {
            root.wake()
            lockContext.shouldReFocus()
        }
        function aod(): void { root.lock(true) }
        function wake(): void { root.wake() }
        function mode(): string {
            if (!GlobalStates.screenLocked) return "unlocked"
            return GlobalStates.ambientDisplay ? "aod" : "lockscreen"
        }
        // Restarting the shell while this owns the session lock leaves Hyprland in
        // its crashed-lockscreen fallback, which can only be cleared from a TTY.
        // Anything scripted around `qs kill` should check here first.
        function status(): string {
            return GlobalStates.screenLocked ? "locked" : "unlocked";
        }
    }

    GlobalShortcut {
        name: "lock"
        description: "Locks the screen"

        onPressed: {
            root.lock()
        }
    }

    GlobalShortcut {
        name: "lockFocus"
        description: "Re-focuses the lock screen. This is because Hyprland after waking up for whatever reason"
            + "decides to keyboard-unfocus the lock screen"

        onPressed: {
            root.wake()
            lockContext.shouldReFocus()
        }
    }

    function initIfReady() {
        if (!Config.ready || !Persistent.ready) return;
        if (Config.options.lock.launchOnStartup && Persistent.isNewHyprlandInstance) {
            root.lock();
        } else {
            KeyringStorage.fetchKeyringData();
        }
    }
    Connections {
        target: Config
        function onReadyChanged() {
            root.initIfReady();
        }
    }
    Connections {
        target: Persistent
        function onReadyChanged() {
            root.initIfReady();
        }
    }
}
