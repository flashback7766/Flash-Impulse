import qs.modules.common
import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Pipewire
import Qt5Compat.GraphicalEffects

Item {
    id: root
    required property PwNode node
    readonly property bool muted: node?.audio?.muted ?? false
    enabled: !!node?.audio
    PwObjectTracker {
        objects: [root.node]
    }

    implicitHeight: rowLayout.implicitHeight

    RowLayout {
        id: rowLayout
        anchors.fill: parent
        spacing: Impulse.iconGap

        MouseArea {
            property real size: 36
            Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
            Layout.preferredWidth: size
            Layout.preferredHeight: size

            cursorShape: Qt.PointingHandCursor
            onClicked: if (root.node?.audio) root.node.audio.muted = !root.muted

            hoverEnabled: true
            property bool hovered: containsMouse
            StyledToolTip {
                text: root.muted ? Translation.tr("Click to unmute") : Translation.tr("Click to mute")
            }

            StyledImage {
                id: iconImg
                anchors.fill: parent
                visible: false
                source: {
                    const properties = root.node?.properties
                    const icon = properties?.["application.icon-name"]
                    if (AppSearch.iconExists(icon)) return Quickshell.iconPath(icon, true)
                    return AppSearch.appIconPath(properties?.["node.name"] || root.node?.name)
                }
            }

            Desaturate {
                anchors.fill: iconImg
                source: iconImg
                desaturation: root.muted ? 1.0 : 0.0
                visible: iconImg.status === Image.Ready
                opacity: root.muted ? 0.4 : 1.0

                Behavior on opacity {
                    NumberAnimation {
                        duration: 150
                    }
                }
                Behavior on desaturation {
                    NumberAnimation {
                        duration: 150
                    }
                }
            }

            MaterialSymbol {
                anchors.centerIn: parent
                visible: root.muted || iconImg.status !== Image.Ready
                text: root.node?.isSink ? (root.muted ? "volume_off" : "volume_up")
                    : (root.muted ? "mic_off" : "mic")
                animateChange: true
                iconSize: 22
                color: Appearance.colors.colOnLayer1
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: -4

            StyledText {
                Layout.fillWidth: true
                font.pixelSize: Appearance.font.pixelSize.small
                color: Appearance.colors.colSubtext
                elide: Text.ElideRight
                text: {
                    // application.name -> description -> name
                    const app = Audio.appNodeDisplayName(root.node);
                    // node goes null while this delegate is still on screen, in
                    // the moment between the stream ending and the item being
                    // torn down. Reading through it unguarded threw here.
                    const media = root.node?.properties?.["media.name"];
                    return media != undefined ? `${app} • ${media}` : app;
                }
            }

            StyledSlider {
                id: slider
                value: root.node?.audio?.volume ?? 0
                onMoved: if (root.node?.audio) root.node.audio.volume = value
                configuration: StyledSlider.Configuration.S
            }
        }
    }
}
