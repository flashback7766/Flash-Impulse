import qs.modules.common.widgets
import qs.modules.common
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

RippleButton {
    id: root
    property string buttonIcon
    property alias iconSize: iconWidget.iconSize

    Layout.fillWidth: true
    implicitHeight: Math.max(Impulse.rowHeight, contentItem.implicitHeight + Impulse.gap * 2)
    pressScale: 1
    rippleEnabled: false
    Accessible.role: Accessible.CheckBox
    Accessible.checked: checked
    Accessible.name: text
    font.pixelSize: Appearance.font.pixelSize.small
    
    // Native toggling keeps the checked binding alive across external edits.
    checkable: true

    contentItem: RowLayout {
        spacing: Impulse.gap
        OptionalMaterialSymbol {
            id: iconWidget
            icon: root.buttonIcon
            color: Impulse.muted
            iconSize: Appearance.font.pixelSize.larger
        }
        StyledText {
            id: labelWidget
            Layout.fillWidth: true
            text: root.text
            font: root.font
            wrapMode: Text.Wrap
            color: Impulse.ink
        }
        ImpulseSwitchIndicator {
            checked: root.checked
            mirrored: root.mirrored
            down: root.down
        }
    }
}

