import QtQuick
import Quickshell.Hyprland

// High-resolution touchpads send many small deltas and a zero end event.
// Keep the remainder across cells, but never across separate gestures.
Timer {
    interval: 220
    property real remainder: 0
    onTriggered: remainder = 0

    function scroll(event) {
        if (event.phase === Qt.ScrollBegin || event.phase === Qt.ScrollEnd)
            remainder = 0
        if (event.phase === Qt.ScrollEnd || event.phase === Qt.ScrollMomentum)
            return

        // Ignore incidental vertical jitter during a horizontal swipe.
        // Some touchpads only provide pixels. Count 60 logical px per step.
        const angle = event.angleDelta
        const useAngle = angle.x !== 0 || angle.y !== 0
        const movement = useAngle ? angle : event.pixelDelta
        if (Math.abs(movement.x) > Math.abs(movement.y)) {
            remainder = 0
            return
        }
        const delta = movement.y * (useAngle ? 1 : 2)
        if (!delta) return
        if (delta * remainder < 0) remainder = 0
        remainder += delta
        restart()
        if (Math.abs(remainder) < 120) return
        Hyprland.dispatch(remainder < 0 ? 'hl.dsp.focus({workspace = "r+1"})' : 'hl.dsp.focus({workspace = "r-1"})')
        remainder %= 120
    }
}
