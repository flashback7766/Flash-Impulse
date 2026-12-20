pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import qs.modules.common

// Confine smoothing to deliberate wheel steps. Touchpad pixels, scrollbar
// drags and ListView's own position corrections must stay frame-synchronous.
MouseArea {
    id: input
    required property Flickable view
    readonly property var prefs: Config.options.interactions.scrolling
    readonly property real minY: view.originY - view.topMargin
    readonly property real maxY: Math.max(minY, view.originY + view.contentHeight + view.bottomMargin - view.height)
    parent: view.contentItem
    // Nested views and controls get first refusal before this viewport.
    z: -1
    x: view.contentX
    y: view.contentY
    width: view.width
    height: view.height
    acceptedButtons: Qt.NoButton
    visible: view.interactive && maxY > minY
    onVisibleChanged: if (!visible) step.stop()
    onMaxYChanged: if (step.running && step.to > maxY) step.stop()
    onMinYChanged: if (step.running && step.to < minY) step.stop()

    Connections {
        target: input.view
        function onMovementStarted() { step.stop() }
    }
    Connections {
        target: input.view.ScrollBar.vertical
        function onPressedChanged() { if (target.pressed) step.stop() }
    }
    ImpulseMove {
        id: step
        target: input.view
        property: "contentY"
        time: 155
    }
    onWheel: event => {
        const pixels = event.pixelDelta
        const angle = event.angleDelta
        const movement = pixels.x || pixels.y ? pixels : angle
        if (!movement.y || Math.abs(movement.x) > Math.abs(movement.y) || event.modifiers & Qt.ShiftModifier) {
            event.accepted = false
            return
        }
        // Wayland mice can report 10px and 120 angle units together.
        const threshold = Math.max(1, prefs.mouseScrollDeltaThreshold)
        const discrete = Math.abs(angle.y) >= threshold && (!pixels.y || angle.y % 120 === 0)
        if (!discrete && !prefs.fasterTouchpadScroll) {
            step.stop()
            event.accepted = false
            return
        }
        const distance = discrete ? -angle.y / threshold * prefs.mouseScrollFactor
            : -movement.y * prefs.touchpadScrollFactor / 100
        const here = view.contentY
        const base = discrete && step.running && (step.to - here) * distance > 0 ? step.to : here
        const next = Math.max(minY, Math.min(base + distance, maxY))
        if (next === here) {
            // Reversing at the start of a step cancels the pending move.
            step.stop()
            event.accepted = false
            return
        }
        if (next === base && step.running) {
            // The target has hit the edge, the viewport has not. Keep the
            // current easing and don't start scrolling the parent yet.
            event.accepted = true
            return
        }
        step.stop()
        view.cancelFlick()
        if (discrete && Impulse.motion && Math.abs(next - here) > 1) {
            step.from = here
            step.to = next
            step.start()
        } else {
            view.contentY = next
        }
        event.accepted = true
    }
}
