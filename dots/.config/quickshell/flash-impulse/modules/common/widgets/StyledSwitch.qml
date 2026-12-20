import qs.modules.common
import QtQuick
import QtQuick.Controls

Switch {
    id: root
    implicitWidth: Impulse.touchHeight
    implicitHeight: Impulse.controlHeight
    PointingHandInteraction {}
    background: Rectangle {
        radius: Impulse.controlRadius
        color: root.hovered ? Qt.alpha(Impulse.ink, 0.06) : "transparent"
        border.width: root.visualFocus ? 1 : 0
        border.color: Impulse.accent
        Behavior on color { ColorAnimation { duration: Impulse.ms(145) } }
    }
    indicator: ImpulseSwitchIndicator {
        anchors.centerIn: parent
        mirrored: root.mirrored
        checked: root.checked
        down: root.down
        position: root.position
        dragging: root.pressed
    }
}
