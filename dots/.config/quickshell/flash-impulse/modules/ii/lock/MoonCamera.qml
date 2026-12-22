pragma ComponentBehavior: Bound
import QtQuick

// X is the altitude above the landing site, Y the distance into space.
// One scalar preserves Y <= X even if wake or re-lock reverses a flight.
NumberAnimation {
    id: camera
    target: camera
    property: "progress"
    to: 1
    property bool activeScene: true
    property real durationScale: 1
    onActiveSceneChanged: if (!activeScene) {
        stop()
        origin = destination = Qt.point(0, 0)
        cut = 0
        progress = 1
    }
    property real progress: 1
    property point origin: Qt.point(0, 0)
    property point destination: Qt.point(0, 0)
    property real cut: 0
    readonly property point position: at(progress)
    readonly property point handoff: at(cut)

    function at(t: real): point {
        // A longer, gentler deceleration as fine detail comes into focus.
        const u = t + 0.29 * t * (1 - t)
        const f = u * u * (3 - 2 * u)
        return Qt.point(origin.x + (destination.x - origin.x) * f,
                        origin.y + (destination.y - origin.y) * f)
    }
    function fly(x: real, y: real, exitMs = 0) {
        if (!activeScene) return
        if (destination.x === x && destination.y === y && !cut) return
        stop()
        const start = position
        const distance = Math.max(Math.abs(x - start.x), Math.abs(y - start.y))
        const full = !x ? 1480 + 460 * start.y
            : y ? 1490 + 450 * (1 - start.x) : 1620 - 210 * start.y
        const span = Math.round(full * durationScale * Math.sqrt(distance))
        origin = start
        destination = Qt.point(x, y)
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
