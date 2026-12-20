import QtQuick

// Discrete controls (tabs, volume, workspaces) share one gesture threshold.
// Lists instead track each pixel directly in ScrollInput.
Timer {
    id: root
    interval: 220
    property real remainder: 0
    signal stepped(int direction)
    onTriggered: remainder = 0

    function step(ax, ay, px, py, phase) {
        if (phase === Qt.ScrollBegin || phase === Qt.ScrollEnd || phase === Qt.ScrollMomentum)
            remainder = 0
        if (phase === Qt.ScrollEnd || phase === Qt.ScrollMomentum) return 0

        // Wayland may deliver a mouse notch as both 120 units and 10px.
        const precise = (px || py) && !(ay && ay % 120 === 0)
        const x = precise ? px : ax
        const y = precise ? py * 2 : ay
        if (Math.abs(x) > Math.abs(precise ? py : ay)) {
            remainder = 0
            return 0
        }
        if (!y) return 0
        if (remainder * y < 0) remainder = 0
        remainder += y
        restart()
        if (Math.abs(remainder) < 120) return 0
        const direction = remainder < 0 ? 1 : -1
        remainder %= 120
        return direction
    }

    function scroll(event) {
        const angle = event.angleDelta
        const pixels = event.pixelDelta
        const direction = step(angle.x, angle.y, pixels.x, pixels.y, event.phase)
        // Don't leak partial steps to the volume/brightness area underneath.
        event.accepted = true
        if (direction) stepped(direction)
    }
}
