import qs.modules.common
import QtQuick
import QtQuick.Controls

Switch {
    id: root
    property real scale: 0.75 // Default in m3 spec is huge af
    implicitHeight: 32 * root.scale
    implicitWidth: 52 * root.scale
    property color activeColor: Appearance?.colors.colPrimary ?? "#685496"
    property color inactiveColor: Appearance?.colors.colSurfaceContainerHighest ?? "#45464F"

    PointingHandInteraction {}

    // Custom track styling
    background: Rectangle {
        width: parent.width
        height: parent.height
        radius: Appearance?.rounding.full ?? 9999
        color: root.checked ? root.activeColor : root.inactiveColor
        border.width: root.visualFocus ? 1 : 0
        border.color: root.checked ? root.activeColor : Impulse.muted

        Behavior on color {
            animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
        }
        Behavior on border.color {
            animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
        }
    }

    // Custom thumb styling
    indicator: Rectangle {
        width: height + (root.down ? 3 : 0)
        height: root.height - 6
        radius: height / 2
        color: root.checked ? Appearance.colors.colOnPrimary : Impulse.muted
        anchors.verticalCenter: parent.verticalCenter
        property real travel: root.mirrored ? 1 - root.position : root.position
        x: 3 + travel * (root.width - width - 6)
        Behavior on travel { enabled: !root.pressed; ImpulseMove { time: 195 } }
        Behavior on width { ImpulseMove { time: 130 } }
        Behavior on color { ColorAnimation { duration: Impulse.ms(135) } }
    }
}
