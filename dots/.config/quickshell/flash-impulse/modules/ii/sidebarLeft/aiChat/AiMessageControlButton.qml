import qs.modules.common
import qs.modules.common.widgets
import QtQuick

ImpulseButton {
    id: button
    property string buttonIcon
    property bool activated: false
    property bool destructive: false
    toggled: activated
    implicitWidth: Impulse.compactHeight
    implicitHeight: Impulse.compactHeight
    colBackgroundHover: Impulse.raised
    colBackgroundToggled: destructive ? Qt.alpha(Impulse.danger, 0.16) : Impulse.warmTint
    colBackgroundToggledHover: Qt.alpha(destructive ? Impulse.danger : Impulse.accent, 0.22)
    contentItem: MaterialSymbol {
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        iconSize: 18
        text: button.buttonIcon
        animateChange: true
        animationDistanceY: 4
        color: button.activated || button.hovered
            ? (button.destructive ? Impulse.danger : Impulse.accent) : Impulse.muted
        Behavior on color { ColorAnimation { duration: Impulse.ms(120) } }
    }
}
