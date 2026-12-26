import QtQuick
import QtTest
import "../dots/.config/quickshell/flash-impulse/services/SuperWallpapers.js" as Super
import "../dots/.config/quickshell/flash-impulse/modules/ii/lock"

TestCase {
    name: "SuperWallpapers"
    SceneCamera { id: camera }
    function init() {
        camera.activeScene = false
        camera.enableLoops = false
        camera.tracks = null
        camera.durationScale = 1
        camera.activeScene = true
    }

    function test_library_and_selection() {
        const earth = { family: "earth", key: "earth-123456789abc", builds: ["Xiaomi 1.0"], count: 5 }
        const peak = { family: "snowmountain", key: "snowmountain-ff1234567890", builds: ["Port 2"], count: 7 }
        const packs = Super.library(JSON.stringify({ version: 1, packs: [
            earth, peak, earth, Object.assign({}, earth, { key: "../etc/passwd" }),
            Object.assign({}, earth, { key: "mars-aabbccddeeff" }), Object.assign({}, peak, { count: 8 }), null
        ] }))
        compare(packs.length, 2)
        compare(Super.library("???"), [])
        compare(Super.choice(packs, peak.key + ":0").site, 0)
        compare(Super.choice(packs, earth.key + ":5").site, 5)
        for (const token of ["", ":0", ":01", ":-1", ":2:x", ":2.5", ":6", ":NaN", ":1/.."])
            compare(Super.choice(packs, earth.key + token), null)
    }

    function test_mountain_time() {
        const boundaries = [[0,7], [300,1], [480,2], [720,3], [1020,4], [1120,5], [1160,6], [1200,7]]
        for (const [minute, expected] of boundaries) {
            compare(Super.mountainPhase(new Date(2026, 1, 3, 0, minute)), expected)
            compare(Super.mountainPhase(new Date(2026, 1, 3, 0, minute - 1)), expected === 1 ? 7
                : minute === 0 ? 7 : expected - 1)
        }
    }

    function keys(stride) {
        const paths = {}
        const starts = { home: 1, lock: 2, aod: 3 }
        for (const start of Object.keys(starts)) for (const end of Object.keys(starts)) {
            if (start === end) continue
            const rows = []
            for (let i = 0; i <= 60; ++i) {
                const t = i / 60
                rows.push(stride === 2 ? [t, t*t] : Array(48).fill(starts[start]*(1-t) + starts[end]*t))
            }
            paths[start+"2"+end] = rows
        }
        return paths
    }

    function test_malformed_clips() {
        const curves = keys(2)
        verify(Super.tracks(JSON.stringify(curves), 2))
        compare(Super.tracks(JSON.stringify(curves), 48), null)
        curves.lock2home[15][1] = 4
        compare(Super.tracks(JSON.stringify(curves), 2), null)
        const shapes = keys(48)
        shapes.home2lock.pop()
        compare(Super.tracks(JSON.stringify(shapes), 48), null)
        compare(Super.tracks("{}", 48), null)
    }

    function test_six_paths() {
        camera.tracks = keys(48)
        for (const [x, y, clip, first, last] of [
            [1,0,"home2lock",1,2], [1,1,"lock2aod",2,3], [0,0,"aod2home",3,1],
            [1,1,"home2aod",1,3], [1,0,"aod2lock",3,2], [0,0,"lock2home",2,1]
        ]) {
            camera.fly(x, y)
            compare(camera.clip, clip)
            compare(camera.at(0).bodies[0], first)
            compare(camera.at(.5).bodies[0], (first + last) / 2)
            compare(camera.at(1).bodies[47], last)
            camera.complete()
            compare(camera.frame.x, x)
            compare(camera.frame.y, y)
        }
    }

    function test_handoff_and_interruptions() {
        for (const clip of [null, keys(2), keys(48)]) {
            init()
            camera.tracks = clip
            camera.fly(1, 1)
            camera.complete()
            camera.fly(0, 0, 340)
            const handoff = camera.handoff
            verify(camera.cut > 0 && camera.cut < 1)
            camera.startFlight()
            compare(camera.frame, handoff)
            camera.stop()
            camera.progress = .39
            const old = camera.frame
            camera.fly(1, 0)
            compare(camera.at(0), old)
            for (let i = 0; i < 61; ++i) {
                const frame = camera.at(i / 60)
                verify(frame.y >= 0 && frame.y <= frame.x && frame.x <= 1)
            }
            camera.complete()
            compare(camera.frame.x, 1)
            compare(camera.frame.y, 0)
        }
    }

    function test_stalled_release_preserves_camera_time() {
        camera.tracks = pack("earth")
        camera.fly(1, 0)
        camera.complete()
        camera.fly(0, 0, 450)
        for (let t = 150; t <= 450; t += 15) camera.advanceExit(t)
        fuzzyCompare(camera.progress * camera.span, 334, .001)
        compare(camera.duration, camera.span - 334)
        const last = camera.frame
        camera.startFlight()
        compare(camera.frame, last)
        camera.complete()
        compare(camera.frame.x, 0)
    }

    function test_mountain_and_disabled_motion() {
        camera.tracks = keys(2)
        camera.fly(1, 1)
        compare(camera.at(.5).y, .5)
        compare(camera.at(.5).sky, .25)
        camera.complete()
        camera.durationScale = 0
        camera.fly(0, 0, 250)
        compare(camera.cut, 0)
        compare(camera.frame.sky, 0)
        compare(camera.running, false)
        camera.activeScene = false
        compare(camera.frame, null)
    }

    function pack(kind) {
        const stride = { geometry: 96, snowmountain: 10, earth: 24, mars: 24, saturn: 24 }[kind]
        const tracks = { format: 2, kind, fov: 60, ms: {} }
        if (kind === "earth" || kind === "mars") {
            tracks.spin = 2
            tracks.filament = kind === "earth"
            tracks.land = Array(12).fill(1)
            tracks.tilt = 30
            tracks.arc = -2.52
        }
        if (kind === "saturn") {
            tracks.sphere = [1,0,0,0,1,0,0,0,1]
            tracks.effect = 1
            tracks.sky = [.75,1,.3]
        }
        if (stride === 24) {
            const e = [0,0,0, 0,90,0, 0,0,0, 0,0,0, 1,1]
            tracks.light = { home: e, lock: e, aod: e }
        }
        const names = ["home", "lock", "aod"]
        for (const a of names) for (const b of names) {
            if (a === b && kind !== "geometry") continue
            const key = a === b ? a : a+"2"+b
            tracks.ms[key] = a === b ? 10000 : 1300
            const start = Array(stride).fill(0), end = Array(stride).fill(0)
            end[0] = 1
            if (stride === 24) {
                start[14] = end[14] = -1
                start[15] = end[15] = 60
                start[20] = Number(a === "aod")
                end[20] = Number(b === "aod")
                end[21] = end[22] = 1
                start[23] = a === "home" ? 170 : 0
                end[23] = b === "home" ? 170 : start[23]-10
            }
            tracks[key] = [start, end]
        }
        return tracks
    }

    function test_native_rigs() {
        for (const kind of ["geometry", "snowmountain", "earth", "mars", "saturn"]) {
            init()
            const input = pack(kind)
            camera.tracks = Super.tracks(JSON.stringify(input), kind)
            verify(!!camera.tracks, kind)
            for (const [x,y] of [[1,1], [1,0], [0,0], [1,0], [1,1], [0,0]]) {
                const old = camera.frame
                camera.fly(x, y)
                compare(camera.at(0), old)
                compare(camera.span, 1300)
                for (const t of [.0001, .17, .49, .85, 1]) {
                    const point = camera.at(t)
                    verify((point.pose ?? point.bodies).every(n => Number.isFinite(n)))
                }
                camera.complete()
            }
            compare(JSON.stringify(camera.tracks), JSON.stringify(input))
            input.home2lock[0].pop()
            compare(Super.tracks(JSON.stringify(input), kind), null)
        }
        const peak = pack("snowmountain")
        peak.follow = 2.5
        peak.ms.home2lock = 3600
        camera.activeScene = false
        camera.tracks = Super.tracks(JSON.stringify(peak), peak.kind)
        camera.activeScene = true
        camera.fly(1,0)
        fuzzyCompare(camera.at(1/216).pose[0], 2.5/60, .00001)
        camera.complete()
    }

    function test_orbit_rebase_and_handoff() {
        const input = pack("earth")
        camera.tracks = input
        camera.fly(1,0)
        camera.complete()
        compare(camera.frame.pose[23], 160)
        camera.idleTime = .25
        compare(camera.frame.pose[23], 70)
        camera.fly(0,0,260)
        // No jump from the previous flight's final rotation weight.
        fuzzyCompare(camera.at(.00001).pose[23], 70.001, .0001)
        compare(camera.at(.5).pose[23], 120)
        const match = camera.handoff
        camera.startFlight()
        compare(camera.frame, match)
        camera.stop()
        camera.progress = .34
        const visible = camera.frame
        camera.fly(1,1)
        compare(camera.at(0), visible)
        fuzzyCompare(camera.at(.00001).pose[23], visible.pose[23], .001)
        camera.complete()
        const raw = JSON.stringify(input)
        for (const bad of [{ spin: 0 }, { tilt: 91 }, { light: {} }, { arc: 1e25 }, { land: [] }])
            compare(Super.tracks(JSON.stringify(Object.assign(JSON.parse(raw), bad)), "earth"), null)
    }

    function test_direct_lock_matches_wake_longitude() {
        for (const kind of ["earth", "mars"]) {
            init()
            const track = pack(kind)
            track.ground = [0, 0, 1, 10]
            track.home2aod[1][23] = 168
            track.aod2lock[1][23] = -101
            camera.tracks = track
            camera.fly(1, 1)
            camera.complete()
            camera.fly(1, 0)
            camera.complete()
            const wake = camera.frame.pose[23]
            fuzzyCompare(wake, 67, .0001)
            camera.fly(0, 0)
            const path = Array.from({length: 61}, (_, i) => camera.at(i/60).pose[23])
            camera.complete()
            camera.fly(1, 0)
            fuzzyCompare(camera.at(.5).pose[23], 118.5, .0001)
            camera.complete()
            fuzzyCompare(camera.frame.pose[23], wake, .0001)
            camera.fly(0, 0)
            for (let i = 0; i <= 60; ++i)
                fuzzyCompare(Super.angle(camera.at(i/60).pose[23] - path[i]), 0, .0001)
            camera.complete()
        }
    }

    function test_landing_pitch_and_coast() {
        const earth = pack("earth")
        for (const invalid of [null, [1,0,0], [0,0,0,10], [1,0,0,90], [1,0,0,-10]]) {
            earth.ground = invalid
            compare(Super.tracks(JSON.stringify(earth), "earth"), null)
        }
        earth.ground = [-1, 0, 0, 10]
        camera.tracks = Super.tracks(JSON.stringify(earth), "earth")
        verify(camera.tracks !== null)
        camera.fly(1, 0)
        camera.complete()
        compare(camera.idle.duration, 3000)
        compare(camera.idle.loops, 1)
        fuzzyCompare(camera.idle.to * 360, 5, .00001)
        camera.fly(0, 0)
        camera.complete()
        compare(camera.idle.duration, 4500)
        compare(camera.idle.loops, 1)
        camera.idleTime = 1/270
        fuzzyCompare(camera.frame.ground, .75/60, .00001)
        camera.idleTime = .45
        const displayed = camera.frame
        verify(displayed.ground > .7 && displayed.ground < .9)
        camera.fly(1, 1)
        compare(camera.at(0), displayed)
        fuzzyCompare(camera.at(.00001).ground, displayed.ground, .0001)
        camera.complete()
        compare(camera.frame.ground, 0)
        camera.durationScale = 0
        camera.fly(0, 0)
        fuzzyCompare(camera.frame.ground, 1 - Math.pow(1 - .75/60, 270), .00001)
        compare(camera.idle.running, false)
    }

    function test_sun_and_short_arc() {
        const track = pack("saturn")
        compare(Super.angle(358), -2)
        compare(Super.angle(-358), 2)
        const pair = Super.daylight(track, "lock2aod", .5)
        const sun = Super.localLight(track, 0, pair, 1)
        fuzzyCompare(sun[0], -Math.SQRT1_2, .00001)
        fuzzyCompare(sun[2], -Math.SQRT1_2, .00001)
    }

    function test_sky_rotation_and_interruptions() {
        const track = pack("mars")
        track.starSize = 2048
        track.sky = [.35, 150, 1]
        camera.tracks = Super.tracks(JSON.stringify(track), track.kind)
        verify(camera.tracks !== null)
        camera.fly(1,0)
        fuzzyCompare(camera.at(1/1.3).stars, 100, .00001)
        camera.complete()
        const end = camera.frame.stars
        compare(camera.idle.duration, 360000)
        camera.idleTime = 2
        fuzzyCompare(camera.frame.stars, end + 1.805, .00001)
        const lap = camera.frame.stars
        camera.idleTime = 0
        fuzzyCompare(camera.frame.stars, lap, .00001)
        // After coasting, both sky and planet wrap at the same instant.
        camera.idleTime = .3
        const first = camera.frame.stars
        camera.idleTime = .8
        fuzzyCompare(Super.angle(camera.frame.stars - first), 90, .00001)
        camera.fly(0,0,260)
        const handoff = camera.handoff
        camera.startFlight()
        compare(camera.frame, handoff)
        camera.stop()
        const current = camera.frame.stars
        camera.fly(1,1)
        fuzzyCompare(camera.at(.000001).stars, current, .001)
        fuzzyCompare(Super.skyAngle(track, "aod2home", null, .5), -62.5, .00001)
        track.starSize = 4096
        compare(Super.tracks(JSON.stringify(track), track.kind), null)
        track.starSize = 2048
        track.sky[1] = -1
        compare(Super.tracks(JSON.stringify(track), track.kind), null)
    }

    function test_particles_survive_an_idle_loop() {
        camera.tracks = pack("saturn")
        camera.fly(1,0)
        camera.complete()
        camera.idleTime = 1
        const last = camera.frame.effectTime
        camera.idleTime = 0
        compare(camera.frame.effectTime, last)
        camera.fly(0,0)
        camera.complete()
        fuzzyCompare(camera.frame.effectTime, last + 1.3, .00001)
    }
}
