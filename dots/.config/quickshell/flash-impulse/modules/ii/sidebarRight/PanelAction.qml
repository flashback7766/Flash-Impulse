pragma ComponentBehavior: Bound
import QtQuick
import qs.modules.common
import qs.modules.common.widgets

RippleButton {
    id: root
    required property string symbol
    required property string hint
    property real symbolRotation: hovered && symbol === "settings" ? 60 : hovered && symbol === "edit" ? -15 : 0
    onSymbolChanged: iconPop.play()
    onToggledChanged: iconPop.play()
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
        id: glyph
        rotation: root.symbolRotation
        Behavior on rotation { ImpulseMove { time: 280 } }
        Behavior on color { ColorAnimation { duration: Impulse.ms(145) } }
        transform: ImpulsePop { id: iconPop; item: glyph; hovered: root.hovered; strength: 0.2 }
        anchors.centerIn: parent
        text: root.symbol
        iconSize: root.symbolSize
        fill: root.filled ? 1 : 0
        color: root.ink
    }
    StyledToolTip { text: root.hint }
}
