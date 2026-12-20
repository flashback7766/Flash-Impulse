pragma ComponentBehavior: Bound
import QtQuick
import qs.modules.common
import qs.modules.common.widgets

RippleButton {
    id: root
    required property string symbol
    required property string hint
    property int symbolSize: 20
    property bool filled: false
    property color ink: toggled ? Impulse.accent : Impulse.ink
    implicitWidth: 36
    implicitHeight: 36
    buttonRadius: 18
    colBackground: Impulse.surface
    colBackgroundHover: Impulse.field
    colBackgroundToggled: Impulse.warmTint
    colBackgroundToggledHover: Qt.lighter(Impulse.warmTint, 1.1)
    Accessible.name: hint
    MaterialSymbol {
        anchors.centerIn: parent
        text: root.symbol
        iconSize: root.symbolSize
        fill: root.filled ? 1 : 0
        color: root.ink
    }
    StyledToolTip { text: root.hint }
}
