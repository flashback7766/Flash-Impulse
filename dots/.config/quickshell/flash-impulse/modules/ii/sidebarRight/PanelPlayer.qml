pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets

Rectangle {
    id: root
    readonly property var player: MprisController.activePlayer
    visible: !!player
    implicitHeight: 108
    radius: 23
    color: Appearance.colors.colSecondaryContainer
    Timer {
        interval: 1000
        running: GlobalStates.sidebarRightOpen && root.visible && !!root.player?.isPlaying
        repeat: true
        onTriggered: root.player?.positionChanged()
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 13
        spacing: 2
        RowLayout {
            Layout.fillWidth: true
            spacing: 5
            Rectangle {
                Layout.preferredWidth: 54
                Layout.preferredHeight: 54
                radius: 14
                color: Appearance.colors.colLayer1
                MaterialSymbol { anchors.centerIn: parent; text: "music_note"; iconSize: 26 }
                Image {
                    anchors.fill: parent
                    source: root.player?.trackArtUrl ?? ""
                    sourceSize: Qt.size(108, 108)
                    asynchronous: true
                    fillMode: Image.PreserveAspectCrop
                }
            }
            ColumnLayout {
                Layout.leftMargin: 5
                Layout.fillWidth: true
                spacing: 2
                StyledText {
                    Layout.fillWidth: true
                    text: StringUtils.cleanMusicTitle(root.player?.trackTitle) || root.player?.identity || ""
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    font.weight: Font.Bold
                    font.pixelSize: 16
                    color: Appearance.colors.colOnSecondaryContainer
                }
                StyledText {
                    Layout.fillWidth: true
                    text: root.player?.trackArtist ?? ""
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    font.pixelSize: 13
                    color: Appearance.colors.colOnSecondaryContainer
                }
            }
            PanelAction {
                symbol: "skip_previous"
                hint: Translation.tr("Previous")
                colBackground: "transparent"
                ink: Appearance.colors.colOnSecondaryContainer
                onClicked: root.player?.previous()
            }
            PanelAction {
                symbol: root.player?.isPlaying ? "pause" : "play_arrow"
                hint: Translation.tr("Play / Pause")
                toggled: true
                implicitWidth: 44
                implicitHeight: 44
                onClicked: root.player?.togglePlaying()
            }
            PanelAction {
                symbol: "skip_next"
                hint: Translation.tr("Next")
                colBackground: "transparent"
                ink: Appearance.colors.colOnSecondaryContainer
                onClicked: root.player?.next()
            }
        }
        RowLayout {
            Layout.fillWidth: true
            StyledText {
                text: StringUtils.friendlyTimeForSeconds(root.player?.position ?? 0)
                font.pixelSize: 12
                color: Appearance.colors.colOnSecondaryContainer
            }
            StyledSlider {
                configuration: StyledSlider.Configuration.Wavy
                animateWave: GlobalStates.sidebarRightOpen && !!root.player?.isPlaying
                enabled: !!root.player?.canSeek && root.player?.length > 0
                value: root.player?.length > 0 ? root.player.position / root.player.length : 0
                trackColor: Qt.alpha(Appearance.colors.colOnSecondaryContainer, 0.25)
                tooltipContent: StringUtils.friendlyTimeForSeconds(value * (root.player?.length ?? 0))
                onMoved: if (root.player) root.player.position = value * root.player.length
            }
            StyledText {
                text: StringUtils.friendlyTimeForSeconds(root.player?.length ?? 0)
                font.pixelSize: 12
                color: Appearance.colors.colOnSecondaryContainer
            }
        }
    }
}
