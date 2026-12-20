pragma ComponentBehavior: Bound
import QtQuick
import qs.modules.common
import qs.modules.common.widgets

ImpulseButton {
    id: root
    required property string symbol
    required property string hint
    property real symbolRotation: 0
    property int symbolSize: 20
    property bool filled: false
    property color ink: toggled ? Impulse.accent : Impulse.ink
    implicitWidth: Impulse.controlHeight
    implicitHeight: Impulse.controlHeight
    Accessible.name: hint
    MaterialSymbol {
        id: glyph
        scale: root.down ? 0.9 : 1
        Behavior on scale { ImpulseMove { time: root.down ? 80 : 215 } }
        rotation: root.symbolRotation
        Behavior on rotation { ImpulseMove { time: 245 } }
        Behavior on color { ColorAnimation { duration: Impulse.ms(145) } }
        anchors.centerIn: parent
        text: root.symbol
        iconSize: root.symbolSize
        fill: root.filled ? 1 : 0
        color: root.ink
    }
    StyledToolTip { text: root.hint }
}
