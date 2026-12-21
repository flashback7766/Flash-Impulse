pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import qs.modules.common
import qs.modules.common.widgets

// Only discrete scroll requests are animated. A Behavior on contentY also
// intercepts ListView's corrections when a recycled row changes height.
ListView {
    id: view
    property bool following: true
    readonly property real lastY: originY + Math.max(0, contentHeight - height)
    readonly property var prefs: Config.options.interactions.scrolling
    boundsBehavior: Flickable.StopAtBounds
    flickableDirection: Flickable.VerticalFlick
    keyNavigationEnabled: false

    function keepEnd() {
        if (following && !moving && !bar.pressed && !step.running && count && height > 0)
            positionViewAtEnd();
    }
    function resume() {
        step.stop();
        cancelFlick();
        following = true;
        Qt.callLater(keepEnd);
    }
    function returnToEnd() {
        if (lastY - contentY > height * 2) {
            // Jump over uncreated rows, then ease the last few lines into view.
            resume()
            if (Impulse.motion) arrive.restart()
        } else scrollBy(Math.max(1, lastY - contentY))
    }
    property real jumpOffset: 0
    transform: Translate { y: view.jumpOffset }
    ImpulseMove { id: arrive; target: view; property: "jumpOffset"; from: 18; to: 0; time: 185 }
    function scrollBy(distance, smooth = true) {
        if (!distance) return;
        const base = step.running && (step.to - contentY) * distance > 0 ? step.to : contentY;
        step.stop();
        cancelFlick();
        const dest = Math.max(originY, Math.min(lastY, base + distance));
        // Remember intent across streaming updates. The endpoint can move
        // between the wheel event and the final frame of the animation.
        step.toEnd = distance > 0 && dest >= lastY;
        following = false;
        // Offscreen heights are estimates. Never animate to an estimated
        // endpoint across a long run of uninstantiated messages.
        if (distance < 0 && dest <= originY && contentY - originY > height * 2) {
            positionViewAtBeginning();
            return;
        }
        if (step.toEnd && lastY - contentY > height * 2) {
            resume();
            return;
        }
        if (smooth && Impulse.motion && Math.abs(dest - contentY) > 1) {
            step.from = contentY;
            step.to = dest;
            step.start();
        } else {
            contentY = dest;
            if (step.toEnd) resume()
            else following = atYEnd;
        }
    }
    function page(key) {
        scrollBy((key === Qt.Key_PageUp ? -1 : 1) * Math.max(1, height - 42));
    }
    ImpulseMove {
        id: step
        target: view
        property: "contentY"
        time: 155
        property bool toEnd: false
        onFinished: {
            if (toEnd) view.resume();
            else view.following = view.atYEnd;
        }
    }
    // The viewport stays put even over code blocks with their own horizontal
    // scroller. Leave horizontal gestures and mouse selection to those blocks.
    MouseArea {
        parent: view
        anchors.fill: parent
        z: 100
        acceptedButtons: Qt.NoButton
        onWheel: event => {
            const pixels = event.pixelDelta;
            const precise = pixels.x !== 0 || pixels.y !== 0;
            const delta = precise ? pixels : event.angleDelta;
            if (!delta.y || Math.abs(delta.x) > Math.abs(delta.y) || event.modifiers & Qt.ShiftModifier) {
                event.accepted = false;
                return;
            }
            const threshold = Math.max(1, view.prefs.mouseScrollDeltaThreshold);
            // Wayland supplies BOTH 10 pixels and 120 angle units for
            // one mouse notch. Prefer the notch for discrete input.
            const angle = event.angleDelta.y;
            const continuous = precise && (!angle || angle % 120 !== 0);
            const gain = view.prefs.fasterTouchpadScroll ? view.prefs.touchpadScrollFactor / 100 : 1;
            const distance = continuous ? delta.y * gain : angle / threshold * view.prefs.mouseScrollFactor;
            view.scrollBy(-distance, !continuous && Math.abs(angle) >= threshold);
            event.accepted = true;
        }
    }
    ScrollBar.vertical: StyledScrollBar {
        id: bar
        implicitWidth: 10
        onPressedChanged: {
            if (pressed) { step.stop(); view.cancelFlick() }
            view.following = !pressed && view.atYEnd;
        }
    }
    onMovementStarted: {
        step.stop();
        following = false;
    }
    onMovementEnded: if (!bar.pressed && !step.running) following = atYEnd
    onOriginYChanged: if (following) Qt.callLater(keepEnd)
    onContentHeightChanged: if (following) Qt.callLater(keepEnd)
    onHeightChanged: if (following) Qt.callLater(keepEnd)
    onCountChanged: {
        if (!count) resume();
        else if (following) Qt.callLater(keepEnd);
    }
    Component.onCompleted: Qt.callLater(keepEnd)
}
