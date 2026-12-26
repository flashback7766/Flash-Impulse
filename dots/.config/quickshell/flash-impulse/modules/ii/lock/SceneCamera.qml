pragma ComponentBehavior: Bound
import QtQuick

// Share one timeline across outputs. Geometry carries six authored motions.
// The other renderers map the two weights to their own camera and lighting.
NumberAnimation {
    id: camera
    target: camera
    property: "progress"
    to: 1
    property bool activeScene: false
    property real durationScale: 1
    property var tracks: null
    readonly property bool mountain: tracks?.home2lock[0].length === 2
    property real progress: 1
    property real cut: 0
    property var origin: null
    property point destination: Qt.point(0, 0)
    property string clip: ""
    readonly property var frame: activeScene ? at(progress) : null
    readonly property var handoff: cut ? at(cut) : null

    onActiveSceneChanged: if (!activeScene) {
        stop()
        origin = null
        clip = ""
        destination = Qt.point(0, 0)
        cut = 0
        progress = 1
    }

    function name(x, y) {
        return y ? "aod" : x ? "lock" : "home"
    }
    function geometry(t, blend) {
        if (!tracks || mountain) return null
        const keys = tracks[clip]
        if (!keys) return tracks.home2lock[0]
        if (t <= 0) return origin?.bodies ?? keys[0]
        if (t >= 1) return keys[60]
        const position = t * 60
        const index = Math.floor(position)
        const u = position - index
        const a = keys[index], b = keys[index + 1]
        const previous = origin?.bodies
        // On interruption, fade the difference between the snapshot and
        // the authored path. Never jump to one of the three resting poses.
        const correction = previous ? (1 - blend) * (1 - blend) : 0
        const row = new Array(48)
        for (let i = 0; i < 48; ++i) {
            const value = a[i] + (b[i] - a[i]) * u
            row[i] = correction ? value + (previous[i] - keys[0][i]) * correction : value
        }
        return row
    }
    function at(t: real): var {
        const x = origin?.x ?? 0, y = origin?.y ?? 0
        let u = t * t * (3 - 2 * t)
        let exposure = u
        const keys = mountain && tracks[clip]
        if (keys) {
            const index = Math.min(59, Math.floor(t * 60))
            const v = t * 60 - index
            const a = keys[index], b = keys[index + 1]
            u = a[0] + (b[0] - a[0]) * v
            exposure = a[1] + (b[1] - a[1]) * v
        }
        const sky = origin?.sky ?? y
        return { x: x + (destination.x - x) * u, y: y + (destination.y - y) * u,
                 sky: sky + (destination.y - sky) * exposure, bodies: geometry(t, u) }
    }

    function fly(x: real, y: real, exitMs = 0) {
        if (!activeScene || (x === destination.x && y === destination.y && !cut)) return
        stop()
        const snapshot = frame
        const distance = Math.max(Math.abs(x - snapshot.x), Math.abs(y - snapshot.y), Math.abs(y - snapshot.sky))
        const span = Math.round((tracks ? 1840 : 1660) * durationScale * Math.sqrt(distance))
        clip = name(destination.x, destination.y) + "2" + name(x, y)
        origin = snapshot
        destination = Qt.point(x, y)
        progress = span ? 0 : 1
        // Authentication owns protocol release. Continue at the exact same
        // pose on the desktop without extending the secure exit deadline.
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
