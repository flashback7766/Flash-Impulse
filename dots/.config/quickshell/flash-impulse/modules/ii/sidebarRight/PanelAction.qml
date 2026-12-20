pragma ComponentBehavior: Bound
import QtQuick
import qs.modules.common
import qs.modules.common.widgets

RippleButton {
    id: root
    required property string symbol
    required property string hint
    property color ink: toggled ? Appearance.colors.colOnPrimary : Appearance.colors.colOnLayer1
    implicitWidth: 36
    implicitHeight: 36
    buttonRadius: 18
    colBackground: Appearance.colors.colLayer1
    Accessible.name: hint
    MaterialSymbol {
        anchors.centerIn: parent
        text: root.symbol
        iconSize: 20
        color: root.ink
    }
    StyledToolTip { text: root.hint }
}
