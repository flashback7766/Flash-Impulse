import QtQuick
import QtTest
import "../dots/.config/quickshell/flash-impulse/modules/ii/background/MoonMotion.js" as Moon
import "../dots/.config/quickshell/flash-impulse/modules/ii/lock"

TestCase {
    name: "MoonCamera"
    MoonCamera { id: camera }

    function init() {
        camera.activeScene = false
        camera.site = 1
        camera.durationScale = 1
        camera.activeScene = true
    }

    function test_projection() {
        camera.fly(1, 0)
        camera.complete()
        camera.fly(0, 0, 450)
        compare(camera.at(0).eye, 22)
        compare(camera.at(0).fov, 15)
        compare(camera.at(1/3).eye, 27)
        compare(camera.at(1/3).fov, 14)
        compare(camera.at(1).eye, 22)
        compare(camera.at(1).fov, 10)
        camera.progress = 1/3
        const apex = camera.frame
        camera.fly(1, 1)
        compare(camera.frame, apex)
        camera.complete()
        camera.fly(0, 0, 610)
        compare(camera.at(0).fov, 18)
        compare(camera.at(1/3).eye, 22)
        verify(camera.at(1/3).fov < 14)
    }

    function test_direct() {
        camera.fly(1, 1)
        let last = -1
        for (let i = 0; i <= 100; ++i) {
            const p = camera.at(i / 100)
            verify(p.x > last && p.x <= 1)
            compare(p.x, p.y)
            last = p.x
        }
        camera.complete()
        compare(camera.frame.x, 1)
        compare(camera.frame.y, 1)
    }

    function test_handoff_data() {
        return [{tag: "AOD", y: 1, release: 610},
                {tag: "Lock", y: 0, release: 450}]
    }
    function test_handoff(data) {
        camera.fly(1, data.y)
        camera.complete()
        camera.fly(0, 0, data.release)
        verify(!camera.running && camera.cut > 0 && camera.cut < 1)
        camera.progress = camera.cut
        const secured = camera.frame
        compare(camera.handoff, secured)
        verify(secured.x > 0 && secured.x < 1)
        camera.startFlight()
        compare(camera.frame, secured)
        compare(camera.cut, 0)
        camera.fly(0, 0)
        compare(camera.frame, secured)
        camera.complete()
        compare(camera.frame, camera.surface)
    }

    function test_relock() {
        camera.fly(1, 1)
        camera.complete()
        camera.fly(0, 0, 610)
        camera.progress = camera.cut * 0.6
        const interrupted = camera.frame
        camera.fly(1, 0)
        compare(camera.frame, interrupted)
        compare(camera.cut, 0)
        camera.complete()
        compare(camera.frame, Moon.lock(camera.shot))
        camera.fly(1, 1)
        camera.activeScene = false
        verify(!camera.running)
        compare(camera.frame, camera.surface)
    }

    function test_phase() {
        const start = Date.UTC(2000, 0, 6, 18, 14)
        const month = 29.530588853 * 86400000
        const newMoon = Moon.ambient(start)
        const fullMoon = Moon.ambient(start + Math.round(month / 2))
        verify(Math.abs(newMoon.sun.y) > .99)
        verify(Math.abs(fullMoon.sun.y) < .01)
        for (let day = -30; day <= 30; day++) {
            const p = Moon.ambient(start + 86400000 * day)
            fuzzyCompare(p.sun.length(), 1, .00001)
            fuzzyCompare(p.spin.length(), 1, .00001)
        }
    }

    function test_endpoints() {
        const night = Moon.ambient(0)
        for (let i = 0; i < 15; ++i) {
            const shot = Moon.lock(i)
            const next = Moon.nextShot(i)
            verify(next !== i && next >= 0 && next < 15)
            if (i >= 5 && i <= 9) compare(Moon.flyby(i), null)
            for (let j = 1; j <= 5; ++j) {
                const home = Moon.desktop(j)
                compare(Moon.sample(home, shot, 0, false), home)
                compare(Moon.sample(shot, home, 1, true), home)
                for (let frame = 1; frame <= 12; ++frame) {
                    const p = Moon.sample(shot, home, frame / 12, true)
                    fuzzyCompare(p.spin.length(), 1, .00001)
                    fuzzyCompare(p.sun.length(), 1, .00001)
                    verify(p.eye + p.center.z > 1 && p.fov >= 10 && p.fov <= 15)
                    const reversed = Moon.sample(p, night, .41, false)
                    verify(reversed.y <= reversed.x && reversed.y >= 0 && reversed.x <= 1)
                }
            }
        }
    }

    function test_satellite() {
        const far = Moon.ambient(0)
        const home = Moon.desktop(5)
        const shot = Moon.lock(13, 0, Qt.vector3d(.8, -.74, -1.01))
        const key = Moon.sample(far, shot, 100/1500, false)
        fuzzyCompare(key.craft.scale, .2, .0001)
        compare(key.craft.tile, 8)
        compare(shot.craft.tile, 80)
        compare(Moon.lock(13, 3, shot.craft.pos).craft.tile, 95)
        compare(Moon.sample(shot, home, .8, true).craft, null)
        const going = Moon.sample(shot, far, .16, false)
        compare(Moon.sample(going, home, 0, false), going)
        compare(Moon.sample(going, home, 1, false), home)
        verify(!home.craft && !far.craft)
    }

    function test_interruptedDrift() {
        camera.site = 5
        camera.fly(1, 0)
        camera.complete()
        camera.settle.stop()
        camera.drift = 1.7
        const turned = camera.frame
        compare(turned, Moon.lock(camera.shot, 1.7))
        camera.fly(0, 0, 450)
        compare(camera.frame, turned)
        camera.startFlight()
        camera.complete()
        compare(camera.frame, Moon.desktop(5))
        verify(!camera.settle.running)
        camera.site = 3
        compare(camera.frame, Moon.desktop(3))
    }

    function test_partialWakeKeepsShot() {
        camera.fly(1, 0)
        camera.complete()
        camera.settle.stop()
        camera.drift = 1.3
        const previous = camera.frame
        camera.fly(1, 1)
        camera.progress = .08
        const turning = camera.frame
        camera.fly(1, 0)
        compare(camera.frame, turning)
        compare(camera.at(1), previous)
        camera.complete()
        camera.settle.stop()
        camera.fly(1, 1)
        camera.complete()
        const last = camera.shot
        camera.fly(1, 0)
        verify(camera.shot !== last)
        compare(camera.drift, 0)
    }

    function test_noFlybyReplay() {
        const locked = Moon.lock(1, 1.4, Qt.vector3d(.8, -.74, -1.01))
        const departing = Moon.sample(locked, Moon.ambient(0), .02, false)
        const returning = Moon.sample(departing, locked, .15, false)
        verify(returning.craft.scale >= departing.craft.scale)
        verify(returning.craft.scale <= 1)
        verify(returning.craft.tile >= departing.craft.tile)
    }

    function test_instant() {
        camera.durationScale = 0
        camera.fly(1, 1)
        compare(camera.frame.x, 1)
        compare(camera.frame.y, 1)
        camera.fly(0, 0, 610)
        verify(!camera.running && !camera.cut)
        compare(camera.frame, camera.surface)
    }
}
