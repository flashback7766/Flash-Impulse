import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

TabButton {
    id: root
    property string buttonText
    property string buttonIcon
    Accessible.name: buttonText
    PointingHandInteraction {}
    implicitHeight: Impulse.touchHeight
    background: Rectangle {
        anchors.fill: parent
        anchors.margins: 3
        radius: Impulse.controlRadius
        color: root.down ? Impulse.field : root.hovered ? Impulse.surface : "transparent"
        border.width: root.visualFocus ? 1 : 0
        border.color: Impulse.accent
        Behavior on color { ColorAnimation { duration: Impulse.ms(root.down ? 65 : 145) } }
    }

    contentItem: Item {
        anchors.centerIn: parent
        RowLayout {
            anchors.centerIn: parent
            spacing: 0
            
            Loader {
                id: iconLoader
                active: buttonIcon?.length > 0
                sourceComponent: buttonIcon?.length > 0 ? materialSymbolComponent : null
                Layout.rightMargin: 5
            }

            Component {
                id: materialSymbolComponent
                MaterialSymbol {
                    verticalAlignment: Text.AlignVCenter
                    text: buttonIcon
                    iconSize: Appearance.font.pixelSize.huge
                    fill: root.checked ? 1 : 0
                    color: root.checked ? Appearance.colors.colPrimary : Appearance.colors.colOnLayer1
                    Behavior on color {
                        animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
                    }
                }
            }
            StyledText {
                id: buttonTextWidget
                verticalAlignment: Text.AlignVCenter
                font.pixelSize: Appearance.font.pixelSize.small
                color: root.checked ? Appearance.colors.colPrimary : Appearance.colors.colOnLayer1
                text: buttonText
                Behavior on color {
                    animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
                }
            }
        }
    }
}