pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.ii.overlay

StyledOverlayWidget {
    id: root
    visible: !OverlayContext.captureCommand && (actuallyPinned || OverlayContext.reveal > 0)
    minimumWidth: 310
    minimumHeight: 130

    contentItem: OverlayBackground {
        id: contentItem
        radius: root.contentRadius
        property real padding: Impulse.gap
        ColumnLayout {
            id: contentColumn
            anchors.centerIn: parent
            spacing: Impulse.gap

            Row {
                Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
                spacing: Impulse.gap

                BigRecorderButton {
                    materialSymbol: "screenshot_region"
                    name: Translation.tr("Screenshot region")
                    onClicked: OverlayContext.capture(["qs", "-p", Quickshell.shellPath(""), "ipc", "call", "region", "screenshot"])
                }

                BigRecorderButton {
                    materialSymbol: "photo_camera"
                    name: Translation.tr("Screenshot")
                    onClicked: OverlayContext.capture(["bash", "-c", "grim - | wl-copy"])
                }

                BigRecorderButton {
                    materialSymbol: "screen_record"
                    name: Translation.tr("Record region")
                    onClicked: OverlayContext.capture(["qs", "-p", Quickshell.shellPath(""), "ipc", "call", "region", "recordWithSound"])
                }

                BigRecorderButton {
                    materialSymbol: "capture"
                    name: Translation.tr("Record screen")
                    onClicked: OverlayContext.capture([Directories.recordScriptPath, "--fullscreen", "--sound"])
                }
            }

            ImpulseButton {
                Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
                Layout.fillWidth: false
                buttonRadius: Impulse.controlRadius
                colBackground: Impulse.raised
                colBackgroundHover: Impulse.warmTint
                onClicked: {
                    GlobalStates.overlayOpen = false;
                    Qt.openUrlExternally(`file://${Config.options.screenRecord.savePath}`);
                }
                contentItem: Row {
                    anchors.centerIn: parent
                    spacing: Impulse.iconGap
                    MaterialSymbol {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "animated_images"
                        iconSize: 20
                    }
                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Translation.tr("Open recordings folder")
                    }
                }
            }
        }
    }

    component BigRecorderButton: ImpulseButton {
        id: bigButton
        required property string materialSymbol
        required property string name
        Accessible.name: name
        implicitHeight: 66
        implicitWidth: 66
        buttonRadius: Impulse.controlRadius

        colBackground: Impulse.raised
        colBackgroundHover: Impulse.warmTint

        contentItem: MaterialSymbol {
            anchors.centerIn: parent
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: bigButton.materialSymbol
            iconSize: 26
            color: bigButton.hovered || bigButton.down ? Impulse.accent : Impulse.ink
        }

        StyledToolTip {
            text: bigButton.name
        }
    }
}
