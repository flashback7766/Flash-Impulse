import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts

ImpulseButton {
    id: button

    property string buttonIcon
    property bool pointerInGroup: false
    property bool keyboardActivation: false
    property real size: 144
    property real appear: 1
    readonly property bool emphasized: (focus && !pointerInGroup) || hovered || down
    opacity: appear * (enabled ? 1 : 0.4)
    transform: Translate { y: (1 - button.appear) * 14 }
    Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
    implicitWidth: size
    implicitHeight: 108
    buttonRadius: Impulse.panelRadius
    toggled: emphasized
    colBackground: Impulse.surface
    colBackgroundToggledHover: Impulse.warmTint
    Accessible.name: buttonText
    background: Rectangle {
        color: button.buttonColor
        radius: button.buttonRadius
        border.width: 1
        border.color: button.emphasized ? Impulse.accent : Impulse.line
        Behavior on color { ColorAnimation { duration: Impulse.ms(145) } }
        Behavior on border.color { ColorAnimation { duration: Impulse.ms(175) } }
    }

    Keys.onPressed: event => {
        if ([Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space].includes(event.key)) {
            event.accepted = true
            if (!event.isAutoRepeat) {
                button.keyboardActivation = true
                button.clicked()
                button.keyboardActivation = false
            }
        }
    }
    Keys.onReleased: event => {
        if ([Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space].includes(event.key))
            event.accepted = true
    }

    contentItem: ColumnLayout {
        spacing: button.height < 84 ? 2 : 6
        Item { Layout.fillHeight: true }
        MaterialSymbol {
            Layout.alignment: Qt.AlignHCenter
            text: button.buttonIcon
            iconSize: button.height < 84 ? 22 : 29
            color: button.emphasized ? Impulse.accent : Impulse.ink
            transform: Translate {
                y: button.emphasized ? -2 : 0
                Behavior on y { ImpulseMove { time: 165 } }
            }
        }
        ImpulseText {
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            maximumLineCount: 2
            weight: 590
            text: button.buttonText
        }
        Item { Layout.fillHeight: true }
    }
}
