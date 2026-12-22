//@ pragma UseQApplication
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.modules.common
import qs.services as Services
import qs.modules.common.panels.lock
import qs.modules.ii.bar as Bar
import qs.modules.ii.lock
import qs.modules.ii.background.desktop
import "modules/ii/background/desktop/styles.js" as Styles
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

            function find(item, type, accept = null) {
                if (item instanceof type && (!accept || accept(item))) return item
                for (let child of item.children) {
                    const match = find(child, type, accept)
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
        Bar.BarClockReadout {
            id: clock
            showDate: true
            property Item timeLabel
            property real initialBaseline
            function labelBaseline(label) {
                // Include transforms as well as layout offsets.
                return label.mapToItem(clock, 0, label.baselineOffset).y
            }
            function checkAlignment() {
                timeLabel = bar.find(clock, Text, t => t.text === Services.DateTime.time)
                const date = bar.find(clock, Text, t => t !== timeLabel)
                root.check(date && timeLabel, "clock labels")
                initialBaseline = labelBaseline(timeLabel)
                root.check(Math.abs(initialBaseline - labelBaseline(date)) < 0.01, "clock baseline")
                root.check(date.font.family === timeLabel.font.family
                    && date.font.pixelSize === timeLabel.font.pixelSize, "clock digit size")
            }
        }
        DeskResources {
            id: stats
            editing: false
            width: 336
            height: 192
            underlay: Impulse.base
            settings: Styles.resolve("resources", {
                accent: "#151618", ink: "#151618", background: "#f6f5f1",
                ramColor: "#b1d8bc", gpuColor: "#151618", vramColor: "#151618"
            })
            function checkPalette() {
                const wasDark = Impulse.dark
                Appearance.m3colors.darkmode = true
                cardOpacity = 0
                root.check(Qt.colorEqual(cpuColor, Impulse.accent), "dark CPU label and graph")
                root.check(Qt.colorEqual(valueColor, Impulse.ink), "dark percentages")
                root.check(Qt.colorEqual(ramColor, settings.ramColor), "overrode a readable swatch")
                for (const alpha of [0, 25, 42, 55, 75, 100]) {
                    cardOpacity = alpha
                    for (const c of [cpuColor, ramColor, gpuColor, vramColor, valueColor, detailColor])
                        root.check(contrast(c) >= 4.5, "resource contrast " + alpha + " " + c)
                }
                root.check(Qt.colorEqual(cpuColor, settings.accent), "opaque white card")
                cardOpacity = 0
                Appearance.m3colors.darkmode = false
                root.check(Qt.colorEqual(cpuColor, "#151618") && Qt.colorEqual(valueColor, "#151618"),
                    "light palette didn't restore saved swatches")
                underlay = "#132437"
                root.check(contrast(cpuColor) >= 4.5 && lightText, "dark wallpaper under light theme")
                underlay = "#ece9d6"
                root.check(contrast(cpuColor) >= 4.5 && !lightText, "light wallpaper")
                Appearance.m3colors.darkmode = wasDark
            }
        }
        LockClock {
            id: lockClock
            output: "test-monitor"
            ambient: 0
            locked: 1
            dark: true
            statusVisible: true
        }
        LockSurface { id: dock; anchors.fill: parent; context: mock; clockBox: lockClock.bounds }
    }

    Timer {
        running: true
        interval: 450
        onTriggered: {
            const state = Persistent.states.overlay
            switch (root.step++) {
            case 0:
                stats.checkPalette()
                root.check(Config.options.lock.aod.delay === 10 && Config.options.lock.aod.onBattery
                    && Config.options.lock.aod.brightness === 40,
                    "automatic AOD defaults")
                Config.options.background.widgets.clock.enable = false
                Persistent.states.desktopLayouts = [{
                    output: "test-monitor", items: {clock: {x: 0.5, y: 1, w: 336, h: 160}}, backdrop: 0,
                    styles: {clock: {font: "DejaVu Sans", timeMode: 3, timePattern: "HH:mm:ss"}}
                }]
                const layouts = Services.DesktopLayouts
                const profile = layouts.current("test-monitor")
                layouts.commit(Object.assign({}, profile, {areaWidth: 1200, areaHeight: 850}), true, {})
                root.check(layouts.synced && layouts.current("HDMI-A-1").source === "test-monitor"
                    && layouts.current("HDMI-A-1").styles.clock.timeMode === 3, "shared clock profile")
                layouts.separate()
                root.check(!layouts.synced && !layouts.current("HDMI-A-1")
                    && layouts.current("test-monitor").items.clock.w === 336, "independent profiles restored")
                clock.checkAlignment()
                clock.showDate = false
                Config.options.bar.layout = "floating"
                Config.options.bar.modules.activeWindow = true
                Config.options.bar.modules.workspaces = true
                glyph.icon = Qt.resolvedUrl("assets/icons/desktop-symbolic.svg").toString()
                Config.options.lock.security.requirePasswordToPower = true
                Config.options.lock.materialShapeChars = true
                mock.currentText = "x".repeat(300)
                dock.power(LockContext.ActionEnum.Poweroff)
                root.check(mock.targetAction === LockContext.ActionEnum.Poweroff && !root.requests, "password guard")
                root.check(!dock.minimal, "pending action hidden by password-only mode")
                osd.triggerOsd("volume", "test")
                break
            case 1: {
                const box = lockClock.bounds
                root.check(box.x === (dock.width - 336) / 2 && box.y === lockClock.y + lockClock.height - 160
                    && box.width === 336 && box.height === 160, "lock clock left its desktop position")
                root.check(lockClock.prefs.font === "DejaVu Sans", "lock clock font")
                const panel = bar.find(dock, Rectangle, r => r.dockY !== undefined)
                root.check(panel && panel.y + panel.height <= box.y - Impulse.panelInset, "password overlaps clock")
                lockClock.ambient = 1
                root.check(clock.dateReveal === 0 && clock.labelBaseline(clock.timeLabel) === clock.initialBaseline, "time moved when date hid")
                clock.showDate = true
                clock.duplicate = 3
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
                dock.showDock = false
                root.check(panel.opacity === 0 && mock.currentText.length === 300, "hidden dock or input reset")
                dock.showDock = true
                osd.triggerOsd("brightness")
                root.check(!GlobalStates.osdVolumeOpen && GlobalStates.osdBrightnessOpen && !osd.protectionMessage, "switch")
                osd.triggerOsd("gamma")
                osd.hide()
                break
            }
            case 2: {
                const restoredDock = bar.find(dock, Rectangle, r => r.dockY !== undefined)
                root.check(restoredDock.opacity === 1, "password panel failed to return")
                const password = bar.find(dock, TextInput, t => t.echoMode === TextInput.Password)
                root.check(dock.minimal && password && !password.shapes && !password.passwordMaskDelay,
                    "password-only mode and immediate masking")
                const center = password.mapToItem(dock, password.width / 2, password.height / 2)
                root.check(Math.abs(center.x - dock.width / 2) <= 1 && Math.abs(center.y - dock.height / 2) <= 1,
                    "password field off center")
                dock.clockBox = Qt.rect(center.x - 130, center.y - 90, 260, 180)
                root.check(restoredDock.y >= center.y + 90 + Impulse.panelInset,
                    "password field obscures centered clock")
                dock.clockBox = Qt.binding(() => lockClock.bounds)
                Config.options.lock.minimal = false
                root.check(!dock.minimal && password.shapes && password.length === 300,
                    "changing styles lost the masked input")
                Config.options.lock.minimal = true
                const resting = bar.find(lockClock, Item, item => item.minuteOnly && item.visible)
                root.check(resting && resting.pattern === "HH:mm", "seconds visible in AOD")
                const digits = bar.find(resting, Text, t => t.font.pixelSize > 36)
                root.check(digits && (resting.GraphicsInfo.api === GraphicsInfo.Software
                    || digits.renderType === Text.CurveRendering), "AOD enlarged native glyphs")
                root.check(Math.abs(lockClock.cx + lockClock.x - dock.width / 2) <= 6, "AOD clock center")
                lockClock.ambient = 0
                root.check(clock.implicitWidth === 0 && !clock.enabled, "hidden clock occupies space")
                clock.duplicate = 0
                root.check(glyph.mix === 0 && (!Impulse.motion || glyph.interpolated), "workspace number fade")
                root.check(!osd.shown && osd.reveal === 0, "OSD dismissed")
                state.open = ["notes", "retired"]
                state.notes.clickthrough = false
                state.notes.pinned = true
                break
            }
            case 3:
                root.check(clock.active && clock.shownReveal === 1 && clock.implicitWidth === clock.fullWidth, "clock failed to return")
                clock.checkAlignment()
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
