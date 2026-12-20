pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets

ImpulseButton {
    id: control
    required property string symbol
    required property string label
    Layout.preferredWidth: 44
    Layout.preferredHeight: 44
    focusPolicy: Qt.NoFocus
    Accessible.name: label
    colBackgroundHover: Impulse.field
    contentItem: MaterialSymbol {
        text: control.symbol
        color: control.toggled ? Impulse.accent : Impulse.ink
        iconSize: 22
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
    StyledToolTip { text: control.label }
}
