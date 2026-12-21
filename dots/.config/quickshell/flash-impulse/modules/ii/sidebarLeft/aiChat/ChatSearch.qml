pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import qs.services
import qs.modules.common
import qs.modules.common.widgets

TextField {
    id: field
    implicitHeight: Impulse.rowHeight
    font.family: Appearance.font.family.main
    font.pixelSize: 14
    color: Impulse.ink
    placeholderTextColor: Impulse.muted
    selectionColor: Impulse.warm
    selectedTextColor: Impulse.warmInk
    leftPadding: Impulse.rowHeight
    rightPadding: length ? Impulse.rowHeight : Impulse.cardInset
    selectByMouse: true
    Accessible.name: placeholderText
    background: Rectangle {
        radius: Impulse.controlRadius
        color: Impulse.base
        border.color: field.activeFocus ? Qt.alpha(Impulse.accent, 0.76) : Impulse.line
        Behavior on border.color { ColorAnimation { duration: Impulse.ms(135) } }
    }
    MaterialSymbol {
        anchors.left: parent.left
        anchors.leftMargin: Impulse.controlInset
        anchors.verticalCenter: parent.verticalCenter
        iconSize: 19
        color: field.activeFocus ? Impulse.accent : Impulse.muted
        text: "search"
    }
    ChatIcon {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        visible: opacity > 0
        opacity: field.length ? 1 : 0
        enabled: !!field.length
        Behavior on opacity { ImpulseMove { time: 135 } }
        symbol: "close"
        hint: Translation.tr("Clear search")
        onClicked: {
            field.clear()
            field.forceActiveFocus()
        }
    }
}
