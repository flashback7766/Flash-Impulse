pragma ComponentBehavior: Bound
import QtQuick
import "../background/MoonMotion.js" as Moon

// One timeline for every output. Snapshot the complete pose before changing
// direction, including the lens and any residual rotation of the locked Moon.
NumberAnimation {
    id: camera
    target: camera
    property: "progress"
    to: 1
    property bool activeScene: true
    property real durationScale: 1
    property int site: 1
    property int shot: -1
    property var shipPosition: null
    property bool enableFlyby: false
    property bool enableDrift: true
    property real progress: 1
    property real cut: 0
    property real drift: 0
    property bool dolly: false
    property var origin: null
    property var destination: null
    readonly property var surface: Moon.desktop(site)
    readonly property var frame: at(progress)
    readonly property var handoff: cut ? at(cut) : null

    onActiveSceneChanged: if (!activeScene) {
        stop()
        settle.stop()
        origin = destination = shipPosition = null
        drift = cut = 0
        progress = 1
    }

    // A finite three-degree turn after locking. No per-frame updates
    // once the shot settles, on the desktop or in ambient mode.
    readonly property NumberAnimation settle: NumberAnimation {
        target: camera
        property: "drift"
        to: 3
    }
    onFinished: if (destination && !destination.y && enableDrift && durationScale && drift < 3) {
        settle.from = drift
        settle.duration = Math.round(1000 * durationScale * (3 - drift))
        settle.start()
    }

    function at(t: real): var {
        if (drift && t >= 1 && destination && !destination.y) return Moon.lock(shot, drift, shipPosition)
        return Moon.sample(origin ?? surface, destination ?? surface, t, dolly)
    }

    function fly(x: real, y: real, exitMs = 0) {
        if (!activeScene) return
        if ((destination?.x ?? 0) === x && (destination?.y ?? 0) === y && !cut) return
        stop()
        settle.stop()
        const snapshot = frame
        const distance = Math.max(Math.abs(x - snapshot.x), Math.abs(y - snapshot.y))
        const span = Math.round(1500 * durationScale * Math.sqrt(distance))
        dolly = !x && !!destination && !destination.y
        // A quick wake can reverse a departure while the previous view
        // still fills the screen. Keep that view and the current flyby.
        if (x && !y && snapshot.x === snapshot.y) {
            shot = Moon.nextShot(shot)
            shipPosition = enableFlyby ? Moon.flyby(shot) : null
            drift = 0
        }
        origin = snapshot
        destination = !x ? null : y ? Moon.ambient(Date.now())
            : Moon.lock(shot, drift, shipPosition)
        progress = span ? 0 : 1
        // A covered layer may receive no Wayland frame callbacks at all.
        // Give it the precise end of the secured segment on its first frame.
        cut = span ? Math.min(1, exitMs / span) : 0
        duration = Math.max(0, span - exitMs)
        if (!cut && span) startFlight()
    }

    function startFlight() {
        from = cut
        progress = cut
        cut = 0
        if (duration) start()
        else progress = 1
    }
}
