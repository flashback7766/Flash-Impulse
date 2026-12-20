pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets

Rectangle {
    id: root
    readonly property var player: MprisController.activePlayer
    readonly property bool playing: !!player?.isPlaying
    implicitHeight: 106
    radius: 9
    color: Impulse.surface
    readonly property color ink: Impulse.ink
    Timer {
        interval: 1000
        running: GlobalStates.sidebarRightOpen && root.visible && root.playing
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
            ClippingRectangle {
                Layout.preferredWidth: 52
                Layout.preferredHeight: 52
                radius: 5
                color: Impulse.field
                MaterialSymbol { anchors.centerIn: parent; text: "music_note"; iconSize: 26; color: Impulse.ink }
                Image {
                    anchors.fill: parent
                    source: root.player?.trackArtUrl ?? ""
                    opacity: status === Image.Ready ? 1 : 0
                    Behavior on opacity { ImpulseMove { time: 155 } }
                    sourceSize: Qt.size(124, 124)
                    asynchronous: true
                    fillMode: Image.PreserveAspectCrop
                }
            }
            ColumnLayout {
                Layout.leftMargin: 7
                Layout.fillWidth: true
                spacing: 2
                ImpulseText {
                    Layout.fillWidth: true
                    text: StringUtils.cleanMusicTitle(root.player?.trackTitle) || root.player?.identity || ""
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    weight: 680
                    font.pixelSize: 17
                    color: root.ink
                }
                ImpulseText {
                    Layout.fillWidth: true
                    opacity: 0.75
                    text: root.player?.trackArtist ?? ""
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    font.pixelSize: 13
                    color: root.ink
                }
            }
            PanelAction {
                symbolSize: 22
                filled: true
                symbol: "skip_previous"
                hint: Translation.tr("Previous")
                colBackground: "transparent"
                ink: root.ink
                onClicked: root.player?.previous()
            }
            PanelAction {
                symbolSize: 22
                filled: true
                symbol: root.player?.isPlaying ? "pause" : "play_arrow"
                hint: Translation.tr("Play / Pause")
                implicitWidth: 38
                implicitHeight: 38
                ink: Impulse.accent
                colBackgroundHover: Impulse.field
                onClicked: root.player?.togglePlaying()
            }
            PanelAction {
                symbolSize: 22
                filled: true
                symbol: "skip_next"
                hint: Translation.tr("Next")
                colBackground: "transparent"
                ink: root.ink
                onClicked: root.player?.next()
            }
        }
        RowLayout {
            Layout.fillWidth: true
            ImpulseText {
                Layout.preferredWidth: 38
                font.features: ({ "tnum": 1 })
                text: StringUtils.friendlyTimeForSeconds(root.player?.position ?? 0)
                font.pixelSize: 12
                color: root.ink
            }
            StyledSlider {
                configuration: StyledSlider.Configuration.S
                trackWidth: 3
                handleHeight: 12
                stopIndicatorValues: []
                highlightColor: root.ink
                handleColor: root.ink
                animateWave: false
                enabled: !!root.player?.canSeek && root.player?.length > 0
                value: root.player?.length > 0 ? root.player.position / root.player.length : 0
                trackColor: Qt.alpha(root.ink, 0.25)
                tooltipContent: StringUtils.friendlyTimeForSeconds(value * (root.player?.length ?? 0))
                onMoved: if (root.player) root.player.position = value * root.player.length
            }
            ImpulseText {
                Layout.preferredWidth: 38
                font.features: ({ "tnum": 1 })
                horizontalAlignment: Text.AlignRight
                text: StringUtils.friendlyTimeForSeconds(root.player?.length ?? 0)
                font.pixelSize: 12
                color: root.ink
            }
        }
    }
}
