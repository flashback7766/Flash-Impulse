// Private headless Sway only. surfaces.sh supplies an isolated shell, mocked
// session actions, keyring, desktop entries and a LockContext without PAM.
//@ pragma UseQApplication
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.services
import qs.modules.common
import qs.modules.ii.background.desktop
import qs.modules.ii.overview
import qs.modules.ii.lock

ShellRoot {
    id: root
    property bool interpolated: false
    property int gameEntry: 0
    property int gameWake: 0
    property int gameExit: 0
    property bool shapedExit: false
    property bool sawTilt: false
    property int departureFrames: 0
    property int manualFrames: 0
    property bool sawWindow: false
    property int windowFrames: 0
    // Supply geometry only to the isolated Hyprland data service. Sway
    // deliberately has no hyprctl. No actual app or its pixels are needed.
    Component.onCompleted: {
        HyprlandData.monitors = [{name: Quickshell.screens[0].name, x: 0, y: 0,
            width: 1280, height: 900, activeWorkspace: {id: 121}}]
        HyprlandData.windowList = [{at: [440, 175], size: [670, 440], workspace: {id: 121},
            mapped: true, hidden: false, title: "private fixture"}]
    }
    Connections {
        target: GlobalStates
        function onCollectLockLayout(parts, tilts) {
            tilts[Quickshell.screens[0].name] = Qt.vector2d(-0.75, 0.25)
            parts.push({output: Quickshell.screens[0].name, kind: "card", radius: 10,
                box: {x: 80, y: 50, w: 320, h: 180}, fill: "#222427", alpha: 40, blur: 0})
        }
        function onDesktopRevealChanged() {
            if (GlobalStates.desktopReveal > 0 && GlobalStates.desktopReveal < 1) {
                if (GlobalStates.screenLocked && GlobalStates.desktopSuspended)
                    console.error("SURFACES_FAIL desktop visible before authentication")
                root.interpolated = true
            }
        }
    }
    DesktopClockAction { id: clockAction; output: "HEADLESS-1" }
    Overview { id: launcher }
    Timer {
        id: reopen
        interval: 75
        onTriggered: launcher.openLauncher()
    }
    Lock {
        id: guard
        onPoseChanged: {
            if (pose.x < 0 || pose.x > 1 || pose.y < 0 || pose.y > pose.x)
                console.error("SURFACES_FAIL invalid Orbit pose", pose)
            if (awaitingFrame && pose.x !== 0)
                console.error("SURFACES_FAIL skipped first lock frame")
            if (!GameMode.active || pose.x <= 0 || pose.x >= 1) return
            // The final game-mode test enters AOD directly from the desktop.
            if (GlobalStates.ambientDisplay && pose.x !== pose.y)
                console.error("SURFACES_FAIL direct AOD crossed the password screen", pose)
            root.gameEntry++
        }
        onReleaseChanged: {
            if (release < 0 || release > 1)
                console.error("SURFACES_FAIL out of bounds on exit", release)
            if (GameMode.active && leaving && Math.abs(release - exitProgress) > 0.005)
                root.shapedExit = true
        }
        onAmbientPhaseChanged: if (GameMode.active && !GlobalStates.ambientDisplay && ambientPhase > 0 && ambientPhase < 1)
            root.gameWake++
        onExitProgressChanged: if (GameMode.active && exitProgress > 0 && exitProgress < 1)
            root.gameExit++
        onDesktopLevelChanged: if (desktopLevel > 0 && desktopLevel < 1 && departure.length) {
            root.departureFrames++
            const tilt = desktopTilts[Quickshell.screens[0].name]
            if (tilt && tilt.x === -0.75 && tilt.y === 0.25) root.sawTilt = true
            if (departure.some(p => p.kind === "window")) root.sawWindow = true
            if (JSON.stringify(departure).includes("private fixture"))
                console.error("SURFACES_FAIL application title copied")
        }
        onVeilChanged: if (preparing && !GlobalStates.screenLocked && veil > 0 && veil < 1) root.manualFrames++
        onRevealChanged: {
            if (GlobalStates.screenLocked || reveal <= 0 || reveal >= 1 || !revealOutputs.length) return
            if (WallpaperSource.superScene && camera.tracks?.format === 2 && camera.running
                    && camera.clip.endsWith("2home") && clientOutputs.length && camera.progress < .7)
                console.error("SURFACES_FAIL clients covered the approach", camera.clip, camera.progress)
            root.windowFrames++
        }
    }

    IpcHandler {
        target: "test"
        function wallpaper(): string {
            if (!WallpaperSource.superScene || !guard.camera.activeScene) return "inactive"
            const {pack, site} = WallpaperSource.choice
            if (!WallpaperSource.motionReady || guard.camera.tracks?.kind !== pack.family
                    || guard.camera.tracks?.format !== 2) return "missing tracks"
            return pack.key + ":" + site
        }
        function tapClock(): void { clockAction.activate() }
        function reverse(): void {
            launcher.toggleLauncher()
            reopen.start()
        }
        function calculation(): string { return LauncherSearch.query }
        function screens(): string { return Quickshell.screens.map(s => s.name).sort().join(",") }
        function form(): string { return guard.formOutput }
        // The headless compositor has a keyboard and no hardware pointer.
        function pointAt(output: string): void { guard.pointerOutput = output }
        function departure(): string {
            return !guard.departure.length && !Object.keys(guard.desktopTilts).length && guard.desktopLevel === 0
                && root.sawWindow && root.sawTilt && root.departureFrames > 1 ? "finished" : "pending"
        }
        function windows(): string {
            if (guard.revealOutputs.length) return guard.leaving ? "ready" : "fading"
            return root.windowFrames > 1 ? "restored" : "absent"
        }
        function manual(): string {
            return !guard.preparing && !guard.fadingOutputs.length && root.manualFrames > 1 ? "finished" : "pending"
        }
        function desktop(): string {
            if (GlobalStates.desktopSuspended && GlobalStates.desktopReveal === 0) return "covered"
            if (guard.leaving && GlobalStates.desktopReveal === 0) return "preparing"
            if (root.interpolated && GlobalStates.desktopReveal === 1) return "restored"
            return "other"
        }
        function gameOrbit(enabled: bool): void {
            // This probe never calls GameMode.ensureLoaded or changes the compositor.
            GameMode.publishedActive = true
            Config.options.background.wallpaperPath = Quickshell.shellPath("assets/images/default_wallpaper_dark.png")
            Config.options.background.interactive = enabled
        }
        function motion(): string {
            if (!GameMode.active || Impulse.motion || Impulse.continuous || Impulse.ms(200)) return "game effects on"
            if (!WallpaperSource.animateLock) return "off"
            return root.gameEntry > 1 && root.gameWake > 1 && root.gameExit > 1 && root.shapedExit ? "played" : "orbit"
        }
        function phase(): string {
            if (guard.leaving) return "finishing"
            if (guard.ambientPhase === 1) return "ambient"
            if (guard.ambientPhase > 0) return "moving"
            return "awake"
        }
    }
}
