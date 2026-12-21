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
        // Exercise the actual left section independently of a running Hyprland.
        Bar.LayoutBar {
            id: bar
            width: 1920
            height: 58
            property Item title
            property Item desktops
            property Item capsule
            property real initialX
            property real initialWidth
            property int samples: 0

            function find(item, type) {
                if (item instanceof type) return item
                for (let child of item.children) {
                    const match = find(child, type)
                    if (match) return match
                }
                return null
            }
            Connections {
                target: bar.capsule
                function onWidthChanged() {
                    bar.samples++
                    root.check(bar.desktops.mapToItem(bar, 0, 0).x === bar.initialX, "moving workspace strip")
                }
            }
        }
        LockSurface { id: dock; anchors.fill: parent; context: mock }
    }

    Timer {
        running: true
        interval: 450
        onTriggered: {
            const state = Persistent.states.overlay
            switch (root.step++) {
            case 0:
                Config.options.bar.layout = "floating"
                Config.options.bar.modules.activeWindow = true
                Config.options.bar.modules.workspaces = true
                glyph.icon = Qt.resolvedUrl("assets/icons/desktop-symbolic.svg").toString()
                Config.options.lock.security.requirePasswordToPower = true
                Config.options.lock.materialShapeChars = true
                mock.currentText = "x".repeat(300)
                dock.power(LockContext.ActionEnum.Poweroff)
                root.check(mock.targetAction === LockContext.ActionEnum.Poweroff && !root.requests, "password guard")
                osd.triggerOsd("volume", "test")
                break
            case 1:
                bar.title = bar.find(bar, Bar.ActiveWindow)
                bar.desktops = bar.find(bar, Bar.DesktopStrip)
                root.check(bar.title && bar.desktops, "left bar controls")
                bar.title.implicitWidth = 80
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
                break
            case 2:
                root.check(glyph.mix === 0 && (!Impulse.motion || glyph.interpolated), "workspace number fade")
                root.check(!osd.shown && osd.reveal === 0, "OSD dismissed")
                state.open = ["notes", "retired"]
                state.notes.clickthrough = false
                state.notes.pinned = true
                break
            case 3:
                bar.initialX = bar.desktops.mapToItem(bar, 0, 0).x
                bar.capsule = bar.title.parent.parent
                bar.initialWidth = bar.capsule.width
                bar.title.implicitWidth = 230
                root.check(OverlayContext.hasPinnedWidgets && OverlayContext.clickableRegions.length === 1, "pinned restore")
                GlobalStates.overlayOpen = true
                break
            case 4:
                root.check(bar.capsule.width > bar.initialWidth && (!Impulse.motion || bar.samples > 1), "title expansion")
                bar.samples = 0
                bar.title.implicitWidth = 80
                GlobalStates.overlayOpen = false
                state.notes.clickthrough = true
                break
            case 5:
                root.check(bar.capsule.width === bar.initialWidth && (!Impulse.motion || bar.samples > 1), "title contraction")
                bar.capsule = null
                root.check(!OverlayContext.clickableRegions.length, "pass through")
                state.open = []
                break
            case 6:
                root.check(!OverlayContext.hasPinnedWidgets && !OverlayContext.clickableRegions.length, "pin cleanup")
                GlobalStates.sessionOpen = true
                console.log("SESSION_READY")
                break
            default:
                if (!GlobalStates.sessionOpen) {
                    console.log("SURFACES_PASS")
                    Qt.quit()
                    return
                }
            }
            // Start the next interval after potentially expensive lazy loads.
            // A repeating timer can catch up before the last animation frame.
            restart()
        }
    }
}
