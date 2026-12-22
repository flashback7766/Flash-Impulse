import QtQuick
import QtTest
import "../dots/.config/quickshell/flash-impulse/modules/ii/lock"

TestCase {
    name: "MoonCamera"
    MoonCamera { id: camera }

    function init() {
        camera.activeScene = false
        camera.durationScale = 1
        camera.activeScene = true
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
        compare(camera.position, Qt.point(1, 1))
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
        const secured = camera.position
        compare(camera.handoff, secured)
        verify(secured.x > 0 && secured.x < 1)
        camera.startFlight()
        compare(camera.position, secured)
        compare(camera.cut, 0)
        camera.fly(0, 0)
        compare(camera.position, secured)
        camera.complete()
        compare(camera.position, Qt.point(0, 0))
    }

    function test_relock() {
        camera.fly(1, 1)
        camera.complete()
        camera.fly(0, 0, 610)
        camera.progress = camera.cut * 0.6
        const interrupted = camera.position
        camera.fly(1, 0)
        compare(camera.position, interrupted)
        compare(camera.cut, 0)
        camera.complete()
        compare(camera.position, Qt.point(1, 0))
        camera.fly(1, 1)
        camera.activeScene = false
        verify(!camera.running)
        compare(camera.position, Qt.point(0, 0))
    }

    function test_instant() {
        camera.durationScale = 0
        camera.fly(1, 1)
        compare(camera.position, Qt.point(1, 1))
        camera.fly(0, 0, 610)
        verify(!camera.running && !camera.cut)
        compare(camera.position, Qt.point(0, 0))
    }
}
