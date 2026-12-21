pragma ComponentBehavior: Bound
import QtQuick
import qs
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.modules.common
import qs.modules.common.panels.lock

LockScreen {
    id: root

    // The session lock owns visibility on every output. Never dispatch
    // focus/workspace commands to hide clients, even on a second monitor.
    // Keyboard focus and pointer focus need not agree on a session lock.
    // One pointer owns the dock. Hot-unplug falls back to a live surface.
    property string pointerOutput: ""
    Connections {
        target: Quickshell
        function onScreensChanged() {
            // A reconnected output may reuse the same name. It must wait
            // for a fresh enter before taking the form back.
            if (root.pointerOutput && !Quickshell.screens.some(s => s.name === root.pointerOutput))
                root.pointerOutput = ""
        }
    }
    readonly property string formOutput: {
        const screens = Quickshell.screens
        if (pointerOutput && screens.some(s => s.name === pointerOutput)) return pointerOutput
        const focused = Hyprland.focusedMonitor?.name
        return screens.find(s => s.name === focused)?.name ?? screens[0]?.name ?? ""
    }
    property real lockedPhase: 0
    property real ambientPhase: 0
    property var departure: []
    property real desktopLevel: 0
    property var revealOutputs: []
    readonly property real reveal: Impulse.phase(GlobalStates.desktopReveal, 0, 0.74)
    onRevealChanged: if (reveal === 1 && revealOutputs.length) revealOutputs = []

    // A manual fade composits a still of our wallpaper and clock over
    // the live clients. The secure surface never samples client pixels.
    property var fadingOutputs: []
    property real veil: 0
    onManualRequested: {
        if (GlobalStates.desktopReveal < 1) return
        const outputs = [...new Set(DesktopClocks.windowShapes().map(w => w.output))]
        if (!outputs.length) return
        fadingOutputs = outputs
        preparing = true
        conceal.start()
    }
    NumberAnimation {
        id: conceal
        target: root
        property: "veil"
        from: 0
        to: 1
        duration: 150
        easing.type: Easing.InOutSine
        onFinished: if (root.preparing && !GlobalStates.screenLocked) root.lock()
    }
    function endManual() {
        conceal.stop()
        preparing = false
        fadingOutputs = []
        veil = 0
    }
    // Changing the input region or unmapping an obscured Wayland layer
    // can block a render thread waiting for its last frame callback.
    // Release it between transitions. A quick unlock reuses it instead.
    Timer {
        interval: 140
        running: root.preparing && root.secured && !root.leaving
            && root.lockedPhase === 1 && root.ambientPhase === (GlobalStates.ambientDisplay ? 1 : 0)
        onTriggered: root.endManual()
    }

    // System locks, suspend and direct AOD go straight to the protected
    // surface. Only public dials and neutral shapes can fade out there.
    NumberAnimation {
        id: dismiss
        target: root
        property: "desktopLevel"
        to: 0
        duration: WallpaperSource.lockMs(340)
        easing.type: Easing.Linear
        onFinished: root.departure = []
    }
    function clearDeparture() {
        dismiss.stop()
        desktopLevel = 0
        departure = []
    }
    function prepareDeparture() {
        clearDeparture()
        if (!GlobalStates.screenLocked || !WallpaperSource.animateLock || !GlobalStates.desktopReveal) return
        const parts = []
        GlobalStates.collectLockLayout(parts)
        const windows = DesktopClocks.windowShapes()
        const full = windows.filter(w => w.full).map(w => w.output)
        // A fullscreen client also covers the bar on its own display.
        const visible = parts.filter(part => !full.includes(part.output))
        for (const window of windows)
            visible.push({kind: "window", output: window.output, box: window.box, full: window.full})
        // A fully covered output has already faded. Recreating the
        // outlines of its apps or widgets would flash them a second time.
        departure = visible.filter(part => !fadingOutputs.includes(part.output))
        if (!departure.length) return
        desktopLevel = GlobalStates.desktopReveal
        dismiss.start()
    }
    onLeavingChanged: {
        if (leaving) {
            enter.stop()
            fade.stop()
            clearDeparture()
            // Pre-map the last frame behind the lock after successful auth.
            // A layer created after protocol release is one frame too late.
            if (WallpaperSource.animateLock && GlobalStates.desktopReveal === 0)
                revealOutputs = [...new Set(DesktopClocks.windowShapes().map(w => w.output))]
        } else if (GlobalStates.screenLocked) {
            lockedPhase *= 1 - exitProgress
            ambientPhase *= 1 - exitProgress
            revealOutputs = []
            transition()
        }
    }

    // Input goes to the veil only while manually locking. On the way
    // back, the workspace is immediately usable after protocol release.
    Variants {
        model: root.preparing ? Quickshell.screens
            : root.revealOutputs.length && root.reveal < 1
                ? Quickshell.screens.filter(s => root.revealOutputs.includes(s.name)) : []
        PanelWindow {
            id: cover
            required property var modelData
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "quickshell:lockReveal"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: root.preparing
                ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            mask: Region { item: root.preparing ? cover.contentItem : null }
            color: "transparent"
            LockScene {
                anchors.fill: parent
                output: cover.modelData?.name ?? ""
                locked: 0
                ambient: 0
                frozen: true
                layer.enabled: true
                opacity: root.preparing ? (root.fadingOutputs.includes(output) ? root.veil : 0) : 1 - root.reveal
            }
        }
    }

    // lockedPhase is the weight of the two secured states together.
    // Interpolate from the current frame so changing direction cannot jump
    // through the password screen, even halfway through a direct AOD lock.
    NumberAnimation { id: enter; target: root; property: "lockedPhase"; to: 1 }
    NumberAnimation { id: fade; target: root; property: "ambientPhase" }

    function transition() {
        if (leaving && GlobalStates.screenLocked) return
        enter.stop()
        fade.stop()
        if (!GlobalStates.screenLocked) {
            lockedPhase = 0
            ambientPhase = 0
            return
        }
        const resting = GlobalStates.ambientDisplay
        const target = resting ? 1 : 0
        const distance = Math.max(1 - lockedPhase, Math.abs(target - ambientPhase))
        // Give the horizon and the last reflection time to settle on wake.
        // The form accepts input from the very first frame.
        const wake = WallpaperSource.orbit ? 780 : 630
        const duration = Math.round(WallpaperSource.lockMs(resting ? 890 : ambientPhase > 0 ? wake : 710) * distance)
        if (!duration) {
            lockedPhase = 1
            ambientPhase = target
            return
        }
        enter.duration = duration
        fade.duration = duration
        fade.to = target
        if (lockedPhase < 1) enter.start()
        if (ambientPhase !== target) fade.start()
    }
    Component.onCompleted: if (GlobalStates.screenLocked) transition()
    Connections {
        target: GlobalStates
        function onScreenLockedChanged() {
            if (GlobalStates.screenLocked) {
                root.revealOutputs = []
                if (root.preparing) {
                    conceal.stop()
                    root.veil = 1
                }
            } else {
                root.pointerOutput = ""
                if (root.preparing) root.endManual()
            }
            root.transition()
            root.prepareDeparture()
        }
        function onAmbientDisplayChanged() { root.transition() }
    }

    lockSurface: Item {
        id: surface
        readonly property string output: parent?.outputName ?? ""
        LockScene {
            id: scene
            anchors.fill: parent
            output: surface.output
            departure: root.departure.filter(part => part.output === surface.output)
            desktopLevel: root.desktopLevel
            locked: root.lockedPhase * (1 - root.exitProgress)
            ambient: root.ambientPhase * (1 - root.exitProgress)
            interactive: !root.leaving
            aim: form.aim
        }
        LockSurface {
            id: form
            anchors.fill: parent
            onWallpaperPressed: at => scene.ripple(at)
            showDock: !!surface.output && surface.output === root.formOutput
            onPointerHere: if (surface.output && !root.leaving) root.pointerOutput = surface.output
            enabled: !root.leaving
            opacity: 1 - Impulse.phase(root.exitProgress, 0, 0.44)
            transform: Translate { y: root.exitProgress * 32 }
            context: root.context
            ambient: GlobalStates.ambientDisplay
            dim: 1 - Math.max(0, root.lockedPhase - root.ambientPhase)
            clockBox: scene.clockBox
            onActivity: root.wake()
            onRestRequested: root.rest()
        }
    }
}
