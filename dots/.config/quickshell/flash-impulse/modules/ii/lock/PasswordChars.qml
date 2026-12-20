pragma ComponentBehavior: Bound
import QtQuick
import qs.modules.common
import qs.modules.common.widgets

// Match the field's native hit testing, caret and horizontal scroll. Only
// allocate the visible marks, including one clipped slot on each edge.
Item {
    id: root
    required property TextInput field
    clip: true
    readonly property real step: Math.max(1, field.contentWidth / Math.max(1, field.length))
    readonly property real offset: field.cursorRectangle.x - field.leftPadding - field.cursorPosition * step
    readonly property int first: Math.max(0, Math.ceil(-offset / step - 0.15))

    Repeater {
        model: Math.max(0, Math.min(root.field.length - root.first, Math.ceil(root.width / root.step) + 2))
        delegate: Rectangle {
            required property int index
            readonly property int position: root.first + index
            readonly property bool selected: position >= root.field.selectionStart && position < root.field.selectionEnd
            width: Math.min(9, root.step * 0.65)
            height: width
            radius: position % 2 ? 2 : width / 2
            rotation: position % 2 ? 45 : 0
            color: selected ? Impulse.warmInk : Impulse.accent
            x: Math.round(root.offset + (position + 0.5) * root.step - width / 2)
            anchors.verticalCenter: parent.verticalCenter
            scale: 0.72
            Component.onCompleted: scale = 1
            Behavior on scale { ImpulseMove { time: 125 } }
        }
    }
}
