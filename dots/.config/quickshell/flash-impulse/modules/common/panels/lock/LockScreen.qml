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
    property Component sessionLockSurface: WlSessionLockSurface {
        id: sessionLockSurface
        color: "transparent"
        Loader {
            active: GlobalStates.screenLocked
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
            function onScreenLockedChanged() {
                if (GlobalStates.screenLocked) {
                    lockContext.reset();
                    lockContext.tryFingerUnlock();
                }
            }
        }

        onUnlocked: (targetAction) => {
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

            // Unlock the keyring if configured to do so
            if (Config.options.lock.security.unlockKeyring) root.unlockKeyring(); // Async
            else KeyringStorage.fetchKeyringData()

            // Unlock the screen before exiting, or the compositor will display a
            // fallback lock you can't interact with.
            GlobalStates.screenLocked = false;

            // Reset
            lockContext.reset();

            // Post-unlock actions
            if (lockContext.alsoInhibitIdle) {
                lockContext.alsoInhibitIdle = false;
                Idle.toggleInhibit(true);
            }
        }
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

    function lock() {
        if (Config.options.lock.useHyprlock) {
            Quickshell.execDetached(["bash", "-c", "pidof hyprlock || hyprlock"]);
            return;
        }
        GlobalStates.screenLocked = true;
        focusRetryTimer.restart();
    }

    IpcHandler {
        target: "lock"

        function activate(): void {
            root.lock();
        }
        function focus(): void {
            lockContext.shouldReFocus();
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
            lockContext.shouldReFocus();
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
