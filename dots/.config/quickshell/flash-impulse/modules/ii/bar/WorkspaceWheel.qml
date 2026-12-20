import QtQuick
import Quickshell.Hyprland

// High-resolution touchpads send many small deltas and a zero end event.
// Keep the remainder across cells, but never across separate gestures.
Timer {
    interval: 220
    property real remainder: 0
    onTriggered: remainder = 0

    function scroll(delta: real) {
        if (!delta) return
        if (delta * remainder < 0) remainder = 0
        remainder += delta
        restart()
        if (Math.abs(remainder) < 120) return
        Hyprland.dispatch(remainder < 0 ? 'hl.dsp.focus({workspace = "r+1"})' : 'hl.dsp.focus({workspace = "r-1"})')
        remainder %= 120
    }
}
