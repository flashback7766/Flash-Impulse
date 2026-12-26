pragma ComponentBehavior: Bound
import QtQuick
import "../../../services/SuperWallpapers.js" as Motion

// One clock drives every screen and both sides of a session-lock handoff.
NumberAnimation {
    id: camera
    target: camera
    property: "progress"
    to: 1
    easing.type: Easing.Linear
    property bool activeScene: false
    property bool enableLoops: false
    property real durationScale: 1
    property var tracks: null
    readonly property bool glass: tracks?.kind === "geometry" || tracks?.home2lock[0].length === 48
    readonly property bool oldPeak: tracks?.home2lock[0].length === 2
    property real progress: 1
    property real idleTime: 0
    property int idleCycles: 0
    property real previousIdle: 0
    property real cut: 0
    property real exitCursor: 0
    property int span: 0
    property real sunTime: .5
    property var origin: null
    property point destination: Qt.point(0, 0)
    property string clip: ""
    readonly property string stateKey: name(destination.x, destination.y)
    readonly property var light: Motion.daylight(tracks, clip, sunTime)
    readonly property var frame: activeScene ? at(progress) : null
    readonly property var handoff: cut ? at(cut) : null

    property NumberAnimation idle: NumberAnimation {
        // EarthMrePlayer stops after 5 degrees on the lock screen, then
        // runs landAutoRot for 4.5 s after the descent. Only Unity's
        // on-lock rotation and the actual ambient clips loop indefinitely.
        readonly property bool landing: !!camera.tracks?.ground && camera.stateKey === "home"
        readonly property bool coast: !!camera.tracks?.filament && camera.stateKey === "lock"
        // Unity's planet turns twice while the sky turns once. Complete
        // both revolutions before resetting their shared continuous time.
        readonly property int turns: camera.tracks?.starSize === 2048 && camera.stateKey === "lock" ? 2 : 1
        target: camera
        property: "idleTime"
        from: 0
        to: coast ? 5 / 360 : turns
        duration: Math.max(1, Math.round((landing ? 4500 : coast ? 3000 :
            camera.tracks?.clouds || camera.tracks?.effect ? 3600000 :
            camera.tracks?.spin ? 360000 * turns / camera.tracks.spin :
            camera.tracks?.ms?.[camera.stateKey] ?? 10000) * camera.durationScale))
        loops: landing || coast ? 1 : Animation.Infinite
        running: camera.activeScene && camera.durationScale > 0 && camera.progress === 1 && !camera.cut
            && (landing || camera.tracks?.kind === "geometry" || (!!camera.tracks?.spin && camera.stateKey === "lock")
                || ((!!camera.tracks?.clouds || !!camera.tracks?.effect) && camera.stateKey !== "aod"))
        paused: running && !camera.enableLoops
    }

    onIdleTimeChanged: {
        // A looping animation resets its value to zero. Keep the particle
        // clock continuous and never replay the initial sky acceleration.
        if (progress === 1 && idleTime < previousIdle && previousIdle > .9 * idle.to
                && idleTime < .1 * idle.to && idle.loops < 0) idleCycles++
        previousIdle = idleTime
    }

    onActiveSceneChanged: if (!activeScene) {
        stop()
        origin = null
        clip = ""
        destination = Qt.point(0, 0)
        cut = 0
        span = 0
        progress = 1
        idleTime = 0
        idleCycles = 0
    }

    function name(x, y) {
        return y ? "aod" : x ? "lock" : "home"
    }
    function at(t: real): var {
        const x = origin?.x ?? 0, y = origin?.y ?? 0, sky = origin?.sky ?? y
        const path = tracks?.[clip]
        if (t <= 0 && path && origin) return origin
        const rest = tracks?.[stateKey]
        let row = null
        let u = t, exposure = t
        if (rest && t >= 1) {
            row = Motion.sample(rest, idleTime, null, 0)
        } else if (path) {
            // An interrupted clip starts at the actual visible pose. For
            // a normal flight the correction is zero at matching endpoints.
            const prev = glass ? origin?.bodies : origin?.pose
            let carry = Math.max(0, 1 - t * 4)
            carry = carry * carry * (3 - 2 * carry)
            if (tracks.follow) {
                // 2.7 Mountain follows each new target from the last pose.
                // Match its reference tick without coupling speed to refresh.
                const decay = Math.pow(1 - tracks.follow / 60, t * tracks.ms[clip] * .06)
                u = exposure = t >= 1 ? 1 : 1 - decay
                carry = 1 - u
            }
            row = Motion.sample(path, u, prev, carry)
            if (light) row = Motion.orbit(tracks, clip, light, row, prev, t, carry,
                stateKey === "lock" && t >= 1 ? idleTime : 0)
            if (oldPeak) {
                u = row[0]
                exposure = row[1]
                row = null
            }
        } else if (tracks) {
            row = tracks.home2lock[0]
        } else {
            u = exposure = t * t * (3 - 2 * t)
        }
        const cycles = t >= 1 && stateKey !== "aod" ? idleCycles * idle.turns + idleTime : 0
        const restSeconds = cycles * 3600
        const elapsed = t * span / 1000
        const skyRest = tracks?.spin ? cycles * (stateKey === "lock" ? 360 / tracks.spin : 4.5) : restSeconds
        // LandscapeRotate follows its local pitch by 0.75 * dt per tick.
        // The next departure must start with exactly the displayed tilt.
        const ground = !tracks?.ground ? 0 : stateKey === "home" && t >= 1
            ? 1 - Math.pow(1 - .75 / 60, 270 * (durationScale ? idleTime : 1))
            : (origin?.ground ?? 0) * (1 - u)
        return { x: x + (destination.x - x) * u, y: y + (destination.y - y) * u,
                 sky: sky + (destination.y - sky) * exposure, bodies: glass ? row : null,
                 ground, stars: Motion.skyAngle(tracks, clip, origin, elapsed + skyRest),
                 effectTime: tracks?.clouds || tracks?.effect ? (origin?.effectTime ?? 0) + elapsed + restSeconds : 0,
                 dustTime: !tracks?.effect ? 0 : stateKey === "home"
                    ? Math.max(0, elapsed - .5) + restSeconds : (origin?.dustTime ?? 0) + elapsed,
                 pose: glass || oldPeak ? null : row }
    }

    function fly(x: real, y: real, exitMs = 0) {
        if (!activeScene || (x === destination.x && y === destination.y && !cut)) return
        const snapshot = frame
        stop()
        const distance = Math.max(Math.abs(x - snapshot.x), Math.abs(y - snapshot.y), Math.abs(y - snapshot.sky))
        const key = stateKey + "2" + name(x, y)
        const authored = tracks?.ms?.[key]
        span = Math.round((authored ?? (tracks ? 1840 : 1660) * Math.sqrt(distance)) * durationScale)
        if (tracks?.light) {
            const now = new Date()
            sunTime = ((now.getHours() * 60 + now.getMinutes()) * 60 + now.getSeconds()) / 86400
        }
        clip = key
        origin = snapshot
        destination = Qt.point(x, y)
        progress = span ? 0 : 1
        idleTime = 0
        idleCycles = 0
        // Authentication owns protocol release. Continue at the exact same
        // pose on the desktop without extending the secure exit deadline.
        exitCursor = 0
        cut = span ? Math.min(1, exitMs / span) : 0
        duration = Math.max(0, span - exitMs)
        if (!cut && span) startFlight()
    }
    // Mapping the release layer can stall a frame on a cold GPU. Transfer
    // the unshown part of that step to the desktop instead of jumping ahead.
    // The authenticated exit retains its own unmodified deadline.
    function advanceExit(elapsedMs: real) {
        if (!cut || elapsedMs <= exitCursor) return
        const step = elapsedMs - exitCursor
        exitCursor = elapsedMs
        if (step > 34) {
            cut = Math.max(progress, cut - (step - 34) / span)
            duration = Math.round(span * (1 - cut))
        }
        progress = Math.min(cut, progress + Math.min(34, step) / span)
    }
    function startFlight() {
        from = cut
        progress = cut
        cut = 0
        if (duration) start()
        else progress = 1
    }
}
