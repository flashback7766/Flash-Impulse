pragma ComponentBehavior: Bound
import QtQuick
import qs.modules.common
import qs.modules.common.widgets

ImpulseButton {
    id: root
    required property string symbol
    required property string hint
    property color ink: toggled || hovered ? Impulse.accent : Impulse.ink
    property int size: Impulse.rowHeight
    property int glyphSize: 20
    implicitWidth: size
    implicitHeight: size
    Accessible.name: hint
    contentItem: MaterialSymbol {
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        iconSize: root.glyphSize
        animateChange: true
        animationDistanceY: 4
        text: root.symbol
        color: root.ink
        Behavior on color { ColorAnimation { duration: Impulse.ms(135) } }
    }
    StyledToolTip { text: root.hint }
}
