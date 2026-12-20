import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts

RippleButton {
    id: button
    property string day
    property int isToday
    property bool bold

    Layout.fillWidth: false
    Layout.fillHeight: false
    implicitWidth: 38; 
    implicitHeight: 38;

    toggled: (isToday == 1)
    buttonRadius: Impulse.controlRadius
    opacity: button.bold ? 0.72 : 1
    Rectangle {
        anchors.fill: parent
        radius: button.buttonRadius
        color: "transparent"
        border.width: 1
        border.color: button.isToday === 1 ? Impulse.warmInk : Impulse.accent
        opacity: button.highlighted ? 1 : 0
        Behavior on opacity { ImpulseMove { time: 155 } }
    }
    
    contentItem: StyledText {
        anchors.fill: parent
        text: day
        font.features: ({ "tnum": 1 })
        horizontalAlignment: Text.AlignHCenter
        font.weight: bold ? Font.DemiBold : Font.Normal
        color: (isToday == 1) ? Appearance.colors.colOnPrimary :
            (isToday == 0) ? Appearance.colors.colOnLayer1 : 
            button.hovered ? Impulse.ink : Qt.alpha(Impulse.muted, 0.83)

        Behavior on color {
            animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
        }
    }
}

