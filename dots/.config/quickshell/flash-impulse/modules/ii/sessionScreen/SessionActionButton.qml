import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts

ImpulseButton {
    id: button

    property string buttonIcon
    property bool keyboardDown: false
    property real size: 144
    property real appear: 1
    readonly property bool emphasized: focus || hovered || keyboardDown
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

    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (event.isAutoRepeat) { event.accepted = true; return }
            keyboardDown = true
            button.clicked()
            event.accepted = true;
        }
    }
    Keys.onReleased: (event) => {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            keyboardDown = false
            event.accepted = true;
        }
    }

    contentItem: ColumnLayout {
        spacing: 6
        Item { Layout.fillHeight: true }
        MaterialSymbol {
            Layout.alignment: Qt.AlignHCenter
            text: button.buttonIcon
            iconSize: 29
            color: button.emphasized ? Impulse.accent : Impulse.ink
            transform: Translate {
                y: button.emphasized ? -2 : 0
                Behavior on y { ImpulseMove { time: 165 } }
            }
        }
        ImpulseText {
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            maximumLineCount: 2
            weight: 590
            text: button.buttonText
        }
        Item { Layout.fillHeight: true }
    }
    StyledToolTip { text: buttonText }
}
