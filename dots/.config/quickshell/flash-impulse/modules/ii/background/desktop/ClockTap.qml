pragma ComponentBehavior: Bound
import QtQuick

MouseArea {
    id: root
    anchors.fill: parent
    property bool movable: false
    readonly property bool down: tap.pressed && !multiTouch
    signal activated()
    signal editRequested()

    Accessible.role: Accessible.Button
    Accessible.onPressAction: activate()
    function activate() {
        if (enabled && visible) activated()
    }

    // Consume the click before it can start a wallpaper ripple. A free
    // classic clock still receives the press on its own drag surface.
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    onPressed: mouse => { if (movable && mouse.button === Qt.LeftButton) mouse.accepted = false }
    cursorShape: movable ? Qt.OpenHandCursor : Qt.PointingHandCursor

    // Qt may deliver a tap for the first contact of a two-finger gesture.
    PointHandler { id: fingerA; target: null; acceptedDevices: PointerDevice.TouchScreen }
    PointHandler { id: fingerB; target: null; acceptedDevices: PointerDevice.TouchScreen }
    readonly property bool multiTouch: fingerA.active && fingerB.active
    TapHandler {
        id: tap
        acceptedButtons: root.acceptedButtons
        acceptedModifiers: Qt.NoModifier
        gesturePolicy: TapHandler.DragThreshold
        onLongPressed: if (!root.movable && !root.multiTouch) root.editRequested()
        onTapped: (point, button) => {
            if (root.multiTouch) return
            if (button === Qt.RightButton) root.editRequested()
            // A native touchscreen tap has no mouse button.
            else if (button === Qt.LeftButton || button === Qt.NoButton) root.activate()
        }
    }
}
