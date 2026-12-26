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
            for (const output of root.pendingOutputs)
                if (!Quickshell.screens.some(s => s.name === output)) root.frameReady(output)
        }
    }
    readonly property string formOutput: {
        const screens = Quickshell.screens
        if (pointerOutput && screens.some(s => s.name === pointerOutput)) return pointerOutput
        const focused = Hyprland.focusedMonitor?.name
        return screens.find(s => s.name === focused)?.name ?? screens[0]?.name ?? ""
    }
    // A single interpolator keeps the two weights identical on the direct
    // desktop ↔ AOD path, including the first frame on a new output.
    property point pose: Qt.point(0, 0)
    readonly property real lockedPhase: pose.x
    readonly property real ambientPhase: pose.y
    readonly property bool betweenPoses: lockedPhase > 0 && lockedPhase < 1
        || ambientPhase > 0 && ambientPhase < 1
    // Shape visual time only. Authentication and the protocol release keep
    // their own deadline. Give the sweep more frames than the small wind-up.
    readonly property real release: {
        const t = exitProgress
        if (!WallpaperSource.live) return t
        const u = 1 - t
        // The pose at an interrupted wake can already be moving quickly.
        if (betweenPoses) return t * (1 - u * u * u * u * u)
        return t + 0.35 * t * u * (1 - 2 * t)
    }
    property real formExit: leaving ? exitProgress : 0
    Behavior on formExit {
        enabled: !root.leaving && GlobalStates.screenLocked
        NumberAnimation { duration: WallpaperSource.lockMs(190); easing.type: Easing.OutCubic }
    }
    property var departure: []
    property var desktopTilts: ({})
    property real desktopLevel: 0
    property var revealOutputs: []
    property var clientOutputs: []
    readonly property real reveal: {
        const normal = Impulse.phase(GlobalStates.desktopReveal, 0, .74)
        // The old 363 ms client fade could finish before the terrain even
        // entered the frame. Only the input-transparent cover follows the
        // final approach. Authentication and the desktop remain independent.
        if (!clientOutputs.length || !travel.activeScene || travel.tracks?.format !== 2
                || !travel.clip.endsWith("2home") || !travel.running) return normal
        return Math.min(normal, Impulse.phase(travel.progress, .73, 1))
    }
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
        onFinished: {
            root.departure = []
            root.desktopTilts = ({})
        }
    }
    function clearDeparture() {
        dismiss.stop()
        desktopLevel = 0
        departure = []
        desktopTilts = ({})
    }
    function prepareDeparture() {
        clearDeparture()
        if (!GlobalStates.screenLocked || !WallpaperSource.animateLock || !GlobalStates.desktopReveal) return
        const parts = []
        const tilts = Object.create(null)
        GlobalStates.collectLockLayout(parts, tilts)
        for (const output of fadingOutputs) delete tilts[output]
        desktopTilts = tilts
        const windows = DesktopClocks.windowShapes()
        const full = windows.filter(w => w.full).map(w => w.output)
        // A fullscreen client also covers the bar on its own display.
        const visible = parts.filter(part => !full.includes(part.output))
        for (const window of windows)
            visible.push({kind: "window", output: window.output, box: window.box, full: window.full})
        // A fully covered output has already faded. Recreating the
        // outlines of its apps or widgets would flash them a second time.
        departure = visible.filter(part => !fadingOutputs.includes(part.output))
        if (!departure.length && !Object.keys(tilts).length) return
        desktopLevel = GlobalStates.desktopReveal
        if (!awaitingFrame) dismiss.start()
    }

    // A cold lock surface can take several refresh intervals to map.
    // Lock immediately, but play the entire wind-up from its first frame.
    property var pendingOutputs: []
    readonly property bool awaitingFrame: pendingOutputs.length > 0
    function frameReady(output) {
        if (!pendingOutputs.includes(output)) return
        if (pendingOutputs.length === 1) beginMotion()
        else pendingOutputs = pendingOutputs.filter(name => name !== output)
    }
    function beginMotion() {
        if (!awaitingFrame) return
        pendingOutputs = []
        if (desktopLevel > 0) dismiss.start()
        transition()
    }
    Timer {
        // Some outputs stop presenting frames during a suspend or hotplug.
        running: root.awaitingFrame
        interval: WallpaperSource.superScene ? 900 : 200
        onTriggered: root.beginMotion()
    }
    onLeavingChanged: {
        if (leaving) {
            flight.stop()
            camera.fly(0, 0, exitDuration)
            // A quick fingerprint can arrive during the short departure.
            // Let those last public indicators finish fading on the lock.
            // Pre-map the last frame behind the lock after successful auth.
            // A layer created after protocol release is one frame too late.
            if (WallpaperSource.animateLock && GlobalStates.desktopReveal === 0) {
                clientOutputs = [...new Set(DesktopClocks.windowShapes().map(w => w.output))]
                revealOutputs = WallpaperSource.imported ? Quickshell.screens.map(s => s.name) : clientOutputs
            }
        } else if (GlobalStates.screenLocked) {
            const remaining = 1 - release
            pose = Qt.point(lockedPhase * remaining, ambientPhase * remaining)
            revealOutputs = []
            transition()
        }
    }

    // Input goes to the veil only while manually locking. On the way
    // back, the workspace is immediately usable after protocol release.
    Variants {
        // Keep the same mapped layer on a fast unlock while the manual
        // fade is still up. Only its input region and opacity change.
        model: Quickshell.screens
        LazyLoader {
            id: coverLoader
            required property ShellScreen modelData
            // The first desktop buffer after unlock may still show the old
            // landing. Cover it, then stop double-compositing a moving moon.
            // Windows retain the full reveal on their own output.
            readonly property real reveal: root.clientOutputs.includes(modelData?.name)
                ? root.reveal : Impulse.phase(GlobalStates.desktopReveal, .085, .23)
            active: !!modelData && (root.preparing || (reveal < 1 && root.revealOutputs.includes(modelData.name)))
            component: PanelWindow {
                id: cover
                screen: coverLoader.modelData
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
                    output: coverLoader.modelData?.name ?? ""
                    locked: 0
                    ambient: 0
                    frozen: true
                    layer.enabled: true
                    opacity: root.preparing ? (root.fadingOutputs.includes(output) ? root.veil : 0) : 1 - coverLoader.reveal
                }
            }
        }
    }

    // lockedPhase is the weight of the two secured states together.
    // Interpolate from the current frame so changing direction cannot jump
    // through the password screen, even halfway through a direct AOD lock.
    PropertyAnimation {
        id: flight
        target: root
        property: "pose"
        property bool reversing: false
        // Orbit eases its geometry at both ends. Accelerate the first lean
        // slightly, or ease away from the current frame after a reversal.
        easing.type: Easing.BezierSpline
        easing.bezierCurve: !WallpaperSource.live ? [0, 0, 1, 1, 1, 1]
            : reversing ? [0.14, 0, 0.38, 0.46, 1, 1]
            : [0.19, 0.29, 0.55, 0.63, 1, 1]
    }

    readonly property var camera: WallpaperSource.superScene ? travel : lunar
    SceneCamera {
        id: travel
        activeScene: WallpaperSource.superScene
        tracks: WallpaperSource.tracks
        // Keep the exact idle pose while the drawer owns the screen. A
        // CPU-only renderer should only draw the finite transitions.
        enableLoops: Impulse.continuous && Quickshell.env("LIBGL_ALWAYS_SOFTWARE") !== "1"
            && (GlobalStates.screenLocked || (!GlobalStates.desktopSuspended
                && !GlobalStates.searchOpen && !GlobalStates.overviewOpen && !GlobalStates.sessionOpen
                && !allFullscreen))
        readonly property bool allFullscreen: Quickshell.screens.length > 0
            && Quickshell.screens.every(screen => Hyprland.workspaces.values.some(workspace =>
                workspace.active && workspace.monitor?.name === screen.name
                && workspace.toplevels.values.some(window => window.wayland?.fullscreen)))
        durationScale: tracks?.format === 2 ? (WallpaperSource.animateLock ? 1 : 0) : WallpaperSource.lockMs(1000) / 1000
    }
    MoonCamera {
        id: lunar
        site: WallpaperSource.moonSite
        enableDrift: !GameMode.saving
        enableFlyby: WallpaperSource.hasSatellite && !GameMode.saving
        activeScene: WallpaperSource.moon
        durationScale: WallpaperSource.lockMs(1000) / 1000
    }
    onExitProgressChanged: {
        if (!leaving || !camera.cut) return
        if (camera === travel && travel.tracks?.format === 2)
            travel.advanceExit(exitDuration * exitProgress)
        else camera.progress = camera.cut * exitProgress
    }
    Binding {
        target: GlobalStates
        property: "wallpaperCamera"
        // Do not redraw a hidden wallpaper while the secure surface moves.
        value: !GlobalStates.screenLocked ? camera.frame
            : root.leaving && camera.cut ? camera.handoff : null
    }
    Connections {
        target: camera
        function onActiveSceneChanged() {
            if (camera.activeScene) root.transition()
        }
    }

    function transition() {
        if (awaitingFrame || (leaving && GlobalStates.screenLocked)) return
        if (!GlobalStates.screenLocked && camera.cut) camera.startFlight()
        else camera.fly(GlobalStates.screenLocked ? 1 : 0, GlobalStates.screenLocked && GlobalStates.ambientDisplay ? 1 : 0)
        flight.stop()
        if (!GlobalStates.screenLocked) {
            pose = Qt.point(0, 0)
            return
        }
        const resting = GlobalStates.ambientDisplay
        const target = resting ? 1 : 0
        const distance = Math.max(1 - lockedPhase, Math.abs(target - ambientPhase))
        // Give the horizon and the last reflection time to settle on wake.
        // The form accepts input from the very first frame.
        const wake = WallpaperSource.live ? 780 : 630
        const span = WallpaperSource.live && betweenPoses ? Math.sqrt(distance) : distance
        const motion = WallpaperSource.imported ? (resting ? 1290 : 1100)
            : (resting ? 890 : ambientPhase > 0 ? wake : 710)
        const duration = Math.round(WallpaperSource.lockMs(motion) * span)
        if (!duration) {
            pose = Qt.point(1, target)
            return
        }
        flight.reversing = betweenPoses
        flight.duration = duration
        flight.to = Qt.point(1, target)
        flight.start()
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
            // Snapshot just the displays present at lock. Wait for both
            // panels without restarting the flight on a later hotplug.
            root.pendingOutputs = GlobalStates.screenLocked && WallpaperSource.animateLock && WallpaperSource.live
                ? Quickshell.screens.map(s => s?.name).filter(Boolean) : []
            root.transition()
            root.prepareDeparture()
        }
        function onAmbientDisplayChanged() { root.transition() }
    }

    lockSurface: Item {
        id: surface
        readonly property string output: parent?.outputName ?? ""
        property bool primed: false
        Connections {
            target: surface.Window.window
            enabled: root.awaitingFrame
            function onFrameSwapped() {
                if (!scene.flightReady) return
                // A queued swap can still be the poster. Force a second
                // presentation after texture upload and shader compilation.
                if (WallpaperSource.superScene && !surface.primed) {
                    surface.primed = true
                    surface.Window.window.update()
                    return
                }
                root.frameReady(surface.output)
            }
        }
        LockScene {
            id: scene
            anchors.fill: parent
            output: surface.output
            departure: root.departure.filter(part => part.output === surface.output)
            desktopLevel: root.desktopLevel
            viewpoint: camera.frame
            desktopTilt: root.desktopTilts[surface.output] ?? Qt.vector2d(0, 0)
            locked: root.lockedPhase * (1 - root.release)
            ambient: root.ambientPhase * (1 - root.release)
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
            opacity: 1 - Impulse.phase(root.formExit, 0, 0.44)
            transform: Translate { y: (form.minimal ? 9 : 22) * (1 - form.opacity) }
            context: root.context
            ambient: GlobalStates.ambientDisplay
            dim: 1 - Math.max(0, root.lockedPhase - root.ambientPhase)
            clockBox: scene.clockBox
            onActivity: root.wake()
            onRestRequested: root.rest()
        }
    }
}
