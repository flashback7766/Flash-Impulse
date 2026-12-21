pragma ComponentBehavior: Bound
import QtQuick
import qs.modules.common
import qs.modules.common.widgets

// Keep the bottom edge anchored while filtering. On a short display a
// flyout can overlap a tall draft, but never extend past the panel.
Rectangle {
    id: root
    required property real anchorY
    required property int preferredWidth
    required property real preferredHeight
    property bool alignRight: false
    property bool isOpen: false
    signal opening()
    signal dismissed()
    function open() {
        if (isOpen) return
        opening()
        isOpen = true
        forceActiveFocus()
    }
    function close() {
        if (!isOpen) return
        isOpen = false
        dismissed()
    }
    function toggle() {
        if (isOpen) close()
        else open()
    }
    width: Math.min(parent?.width ?? 0, preferredWidth)
    height: Math.min(parent?.height ?? 0, preferredHeight)
    x: alignRight ? (parent?.width ?? 0) - width : 0
    y: Math.max(0, anchorY - height - Impulse.gap)
    z: 1000
    color: Impulse.surface
    border.color: Impulse.line
    radius: Impulse.panelRadius
    clip: true
    enabled: isOpen
    visible: isOpen || opacity > 0
    opacity: isOpen ? 1 : 0
    transform: Translate { y: 8 * (1 - root.opacity) }
    Behavior on opacity { ImpulseMove { time: root.isOpen ? 165 : 115 } }
    Keys.onEscapePressed: close()
    MouseArea { anchors.fill: parent; hoverEnabled: true; onWheel: event => event.accepted = true }
}
