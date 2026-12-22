import QtQuick
import QtTest
import "../dots/.config/quickshell/flash-impulse/modules/ii/background/desktop"

Item {
    width: 520; height: 320
    MouseArea {
        id: host
        width: 320; height: 160
        drag.target: clock.movable ? host : null
        ClockTap { id: clock }
    }
    SignalSpy { id: lock; target: clock; signalName: "activated" }
    SignalSpy { id: edit; target: clock; signalName: "editRequested" }
    TestCase {
        name: "DesktopClock"
        when: windowShown

        function init() {
            lock.clear()
            edit.clear()
            clock.enabled = true
            clock.movable = false
            host.x = 0
        }
        function test_click() {
            mousePress(clock, 150, 60)
            compare(lock.count, 0)
            verify(clock.down)
            mouseRelease(clock, 150, 60)
            compare(lock.count, 1)
            compare(edit.count, 0)
        }
        function test_rightClick() {
            mouseClick(clock, 120, 80, Qt.RightButton)
            compare(edit.count, 1)
            compare(lock.count, 0)
        }
        function test_hold() {
            mousePress(clock, 110, 70)
            tryCompare(edit, "count", 1, 2200)
            mouseRelease(clock, 110, 70)
            compare(lock.count, 0)
        }
        function test_blocked() {
            mouseClick(clock, 100, 80, Qt.LeftButton, Qt.ControlModifier)
            mouseClick(clock, 100, 80, Qt.MiddleButton)
            clock.enabled = false
            mouseClick(clock, 100, 80)
            clock.activate()
            compare(lock.count, 0)
        }
        function test_cancelled() {
            mousePress(clock, 150, 60)
            clock.enabled = false
            mouseRelease(clock, 150, 60)
            compare(lock.count, 0)
            verify(!clock.down)
        }
        function test_drag() {
            mouseDrag(clock, 100, 70, 105, 0)
            compare(lock.count, 0)
            compare(edit.count, 0)
        }
        function test_classicDrag() {
            clock.movable = true
            mouseDrag(clock, 80, 80, 110, 0)
            verify(host.x > 0)
            compare(lock.count, 0)
            mouseClick(clock, 100, 70)
            compare(lock.count, 1)
        }
        function test_touch() {
            const t = touchEvent(clock)
            t.press(0, clock, 80, 60).commit()
            wait(25)
            t.release(0, clock, 80, 60).commit()
            tryCompare(lock, "count", 1, 400)
            compare(edit.count, 0)
        }
        function test_twoFingers() {
            const t = touchEvent(clock)
            t.press(0, clock, 80, 60).press(1, clock, 215, 85).commit()
            wait(25)
            t.release(0, clock, 80, 60).release(1, clock, 215, 85).commit()
            compare(lock.count, 0)
        }
        function test_swipe() {
            const t = touchEvent(clock)
            t.press(0, clock, 100, 60).commit()
            wait(25)
            t.move(0, clock, 170, 70).commit()
            wait(30)
            t.release(0, clock, 170, 70).commit()
            compare(lock.count, 0)
        }
    }
}
