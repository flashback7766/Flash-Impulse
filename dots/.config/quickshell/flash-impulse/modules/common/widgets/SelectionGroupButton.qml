import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.services
import qs.modules.common
import qs.modules.common.widgets

GroupButton {
    id: root
    readonly property bool settingsWindow: Window.window?.objectName === "flashImpulseSettings"
    horizontalPadding: settingsWindow ? 10 : 12
    verticalPadding: Impulse.gap
    bounce: false
    property string buttonIcon
    property bool leftmost: false
    property bool rightmost: false
    leftRadius: settingsWindow ? 6 : (toggled || leftmost) ? (height / 2) : Appearance.rounding.unsharpenmore
    rightRadius: settingsWindow ? 6 : (toggled || rightmost) ? (height / 2) : Appearance.rounding.unsharpenmore
    colBackgroundToggled: settingsWindow ? Impulse.warmTint : Appearance.colors.colPrimary
    colBackgroundToggledHover: settingsWindow ? Qt.alpha(Impulse.accent, 0.2) : Appearance.colors.colPrimaryHover
    colBackground: settingsWindow ? Impulse.surface : Appearance.colors.colSecondaryContainer
    colBackgroundHover: settingsWindow ? Impulse.field : Appearance.colors.colSecondaryContainerHover
    colBackgroundActive: Appearance.colors.colSecondaryContainerActive

    contentItem: RowLayout {
        spacing: 4 * (root.buttonText?.length > 0)

        Loader {
            Layout.alignment: Qt.AlignVCenter
            active: root.buttonIcon && root.buttonIcon.length > 0
            visible: active
            sourceComponent: Item {
                implicitWidth: materialSymbol.implicitWidth
                MaterialSymbol {
                    id: materialSymbol
                    anchors.centerIn: parent
                    text: root.buttonIcon
                    iconSize: root.settingsWindow ? 16 : Appearance.font.pixelSize.larger
                    color: root.settingsWindow ? (root.toggled ? Impulse.accent : Impulse.ink) : root.toggled ? Appearance.colors.colOnPrimary : Appearance.colors.colOnSecondaryContainer
                }
            }
        }

        Item {
            implicitWidth: root.buttonText?.length > 0 ? textItem.implicitWidth : 0
            implicitHeight: textMetrics.height // Force height to that of regular text

            TextMetrics {
                id: textMetrics
                font.family: Appearance.font.family.main
                text: "Abc"
            }

            StyledText {
                id: textItem
                font.pixelSize: root.settingsWindow ? 13 : Appearance.font.pixelSize.small
                anchors.centerIn: parent
                color: root.settingsWindow ? (root.toggled ? Impulse.accent : Impulse.ink) : root.toggled ? Appearance.colors.colOnPrimary : Appearance.colors.colOnSecondaryContainer
                text: root.buttonText
            }
        }
    }
}
