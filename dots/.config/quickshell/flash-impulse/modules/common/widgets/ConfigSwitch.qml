import qs.modules.common.widgets
import qs.modules.common
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

RippleButton {
    id: root
    readonly property bool settingsWindow: Window.window?.objectName === "flashImpulseSettings"
    property string buttonIcon
    property alias iconSize: iconWidget.iconSize

    Layout.fillWidth: true
    implicitHeight: Math.max(38, contentItem.implicitHeight + 16)
    pressScale: settingsWindow ? 1 : Appearance.animation.press.scale
    rippleEnabled: !settingsWindow
    Accessible.role: Accessible.CheckBox
    Accessible.checked: checked
    Accessible.name: text
    font.pixelSize: Appearance.font.pixelSize.small
    
    onClicked: checked = !checked

    contentItem: RowLayout {
        spacing: 10
        OptionalMaterialSymbol {
            id: iconWidget
            icon: root.buttonIcon
            color: root.settingsWindow ? Impulse.muted : Appearance.colors.colOnSecondaryContainer
            opacity: root.enabled ? 1 : 0.4
            iconSize: Appearance.font.pixelSize.larger
        }
        StyledText {
            id: labelWidget
            Layout.fillWidth: true
            text: root.text
            font: root.font
            wrapMode: Text.Wrap
            color: root.settingsWindow ? Impulse.ink : Appearance.colors.colOnSecondaryContainer
            opacity: root.enabled ? 1 : 0.4
        }
        Rectangle {
            visible: root.settingsWindow
            implicitWidth: 35
            implicitHeight: 20
            radius: 10
            color: root.checked ? Impulse.warm : Impulse.field
            border.width: 1
            border.color: root.checked ? Impulse.warm : Impulse.line
            Behavior on color { ColorAnimation { duration: Impulse.ms(160) } }
            Rectangle {
                width: root.down ? 17 : 14
                height: 14
                y: 3
                x: root.checked ? parent.width - width - 3 : 3
                radius: 7
                color: root.checked ? Impulse.warmInk : Impulse.muted
                Behavior on x { ImpulseMove { time: 200 } }
                Behavior on width { ImpulseMove { time: 130 } }
                Behavior on color { ColorAnimation { duration: Impulse.ms(145) } }
            }
        }
        StyledSwitch {
            id: switchWidget
            visible: !root.settingsWindow
            down: root.down
            Layout.fillWidth: false
            checked: root.checked
            onClicked: root.clicked()
        }
    }
}

