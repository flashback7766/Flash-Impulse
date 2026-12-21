pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.common.widgets

TextField {
    id: root
    property bool invalid: false
    implicitHeight: Impulse.touchHeight
    font.family: Appearance.font.family.main
    font.pixelSize: 14
    color: Impulse.ink
    leftPadding: Impulse.cardInset
    rightPadding: Impulse.cardInset
    selectionColor: Impulse.warm
    selectedTextColor: Impulse.warmInk
    placeholderTextColor: Impulse.muted
    selectByMouse: true
    clip: true
    Accessible.name: placeholderText
    background: Rectangle {
        radius: Impulse.controlRadius
        color: Impulse.surface
        border.color: root.invalid ? Impulse.danger : root.activeFocus ? Impulse.accent : Impulse.line
        Behavior on border.color { ColorAnimation { duration: Impulse.ms(155) } }
    }
}
