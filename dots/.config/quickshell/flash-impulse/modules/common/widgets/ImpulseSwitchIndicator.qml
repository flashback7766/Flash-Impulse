import QtQuick
import qs.modules.common

// The owning button handles keys, gestures and accessibility. Keep the rail
// the same size even when the surrounding hit target is taller or wider.
Rectangle {
    id: rail
    required property bool checked
    required property bool down
    property bool mirrored: false
    property real position: checked ? 1 : 0
    property bool dragging: false
    implicitWidth: 35
    implicitHeight: 20
    radius: height / 2
    color: checked ? Impulse.warm : Impulse.field
    border.width: 1
    border.color: checked ? Impulse.warm : Impulse.line
    Behavior on color { ColorAnimation { duration: Impulse.ms(160) } }
    Rectangle {
        width: rail.down ? 17 : 14
        height: 14
        anchors.verticalCenter: parent.verticalCenter
        property real travel: rail.mirrored ? 1 - rail.position : rail.position
        x: 3 + travel * (rail.width - width - 6)
        radius: height / 2
        color: rail.checked ? Impulse.warmInk : Impulse.muted
        Behavior on travel { enabled: !rail.dragging; ImpulseMove { time: 195 } }
        Behavior on width { ImpulseMove { time: 130 } }
        Behavior on color { ColorAnimation { duration: Impulse.ms(145) } }
    }
}
