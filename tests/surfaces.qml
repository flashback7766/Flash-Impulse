//@ pragma UseQApplication
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.modules.common
import qs.modules.common.panels.lock
import qs.modules.ii.bar as Bar
import qs.modules.ii.lock
import qs.modules.ii.onScreenDisplay
import qs.modules.ii.overlay
import qs.modules.ii.sessionScreen

// Only run from surfaces.sh, which provides an isolated compositor,
// fake Session singleton and a LockContext without any PAM objects.
ShellRoot {
    id: root
    property int requests: 0
    property int step: 0
    function check(ok, description) {
        if (!ok) {
            console.error("SURFACES_FAIL", step, description)
            Qt.quit()
        }
    }

    SessionScreen {}
    Overlay {}
    OnScreenDisplay { id: osd }
    LockContext {
        id: mock
        onUnlocked: action => {
            root.check(action === LockContext.ActionEnum.Reboot, "unexpected action")
            root.requests++
        }
    }
    PanelWindow {
        color: "transparent"
        anchors { top: true; left: true; bottom: true; right: true }
        WlrLayershell.layer: WlrLayer.Background
        Bar.WorkspaceGlyph {
            id: glyph
            width: 32
            height: 32
            icon: ""
            caption: "3"
            ink: Impulse.ink
            iconInk: Impulse.accent
            monochrome: false
            nerdFont: false
            property bool interpolated: false
            onMixChanged: if (mix > 0 && mix < 1) interpolated = true
        }
        LockSurface { id: dock; anchors.fill: parent; context: mock }
    }

    Timer {
        running: true
        repeat: true
        interval: 450
        onTriggered: {
            const state = Persistent.states.overlay
            switch (root.step++) {
            case 0:
                glyph.icon = Quickshell.iconPath("folder")
                Config.options.lock.security.requirePasswordToPower = true
                Config.options.lock.materialShapeChars = true
                mock.currentText = "x".repeat(300)
                dock.power(LockContext.ActionEnum.Poweroff)
                root.check(mock.targetAction === LockContext.ActionEnum.Poweroff && !root.requests, "password guard")
                osd.triggerOsd("volume", "test")
                break
            case 1:
                root.check(glyph.mix === 1 && (!Impulse.motion || glyph.interpolated), "workspace icon fade")
                glyph.interpolated = false
                glyph.icon = ""
                dock.cancel()
                root.check(mock.targetAction === LockContext.ActionEnum.Unlock, "cancel")
                Config.options.lock.security.requirePasswordToPower = false
                dock.power(LockContext.ActionEnum.Reboot)
                root.check(!root.requests && mock.targetAction === LockContext.ActionEnum.Unlock, "first tap")
                dock.power(LockContext.ActionEnum.Reboot)
                root.check(root.requests === 1, "second tap")
                osd.triggerOsd("brightness")
                root.check(!GlobalStates.osdVolumeOpen && GlobalStates.osdBrightnessOpen && !osd.protectionMessage, "switch")
                osd.triggerOsd("gamma")
                osd.hide()
                state.open = ["notes", "retired"]
                state.notes.clickthrough = false
                state.notes.pinned = true
                break
            case 2:
                root.check(glyph.mix === 0 && (!Impulse.motion || glyph.interpolated), "workspace number fade")
                root.check(!osd.shown && osd.reveal === 0, "OSD dismissed")
                root.check(OverlayContext.hasPinnedWidgets && OverlayContext.clickableRegions.length === 1, "pinned restore")
                GlobalStates.overlayOpen = true
                break
            case 3:
                GlobalStates.overlayOpen = false
                state.notes.clickthrough = true
                break
            case 4:
                root.check(!OverlayContext.clickableRegions.length, "pass through")
                state.open = []
                break
            case 5:
                root.check(!OverlayContext.hasPinnedWidgets && !OverlayContext.clickableRegions.length, "pin cleanup")
                GlobalStates.sessionOpen = true
                console.log("SESSION_READY")
                break
            default:
                if (!GlobalStates.sessionOpen) {
                    console.log("SURFACES_PASS")
                    Qt.quit()
                }
            }
        }
    }
}
