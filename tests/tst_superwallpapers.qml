import QtQuick
import QtTest
import "../dots/.config/quickshell/flash-impulse/services/SuperWallpapers.js" as Super
import "../dots/.config/quickshell/flash-impulse/modules/ii/lock"

TestCase {
    name: "SuperWallpapers"
    SceneCamera { id: camera }
    function init() {
        camera.activeScene = false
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
}
