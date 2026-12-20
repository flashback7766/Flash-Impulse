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
    implicitHeight: 119
    radius: 24
    readonly property color ink: Impulse.dark ? "#f2f0ff" : "#26263c"
    gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0; color: Impulse.dark ? "#34394d" : "#e2e4fa" }
        GradientStop { position: 1; color: Impulse.dark ? "#33313e" : "#e5e0f2" }
    }
    Timer {
        interval: 1000
        running: GlobalStates.sidebarRightOpen && root.visible && !!root.player?.isPlaying
        repeat: true
        onTriggered: root.player?.positionChanged()
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 15
        spacing: 2
        RowLayout {
            Layout.fillWidth: true
            spacing: 5
            ClippingRectangle {
                id: cover
                scale: root.playing ? 1 : 0.88
                rotation: root.playing ? 0 : -5
                Behavior on rotation { ImpulseMove { time: 350 } }
                Behavior on scale { ImpulseMove { time: 350; easing.type: Easing.OutBack } }
                transform: ImpulsePop { id: coverPop; item: cover }
                Layout.preferredWidth: 62
                Layout.preferredHeight: 62
                radius: 14
                color: Impulse.field
                MaterialSymbol { anchors.centerIn: parent; text: "music_note"; iconSize: 26; color: Impulse.ink }
                Image {
                    anchors.fill: parent
                    source: root.player?.trackArtUrl ?? ""
                    onStatusChanged: if (status === Image.Ready) coverPop.play()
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
                    roll: true
                    Layout.fillWidth: true
                    text: StringUtils.cleanMusicTitle(root.player?.trackTitle) || root.player?.identity || ""
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    weight: 680
                    font.pixelSize: 17
                    color: root.ink
                }
                ImpulseText {
                    roll: true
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
                symbolSize: 25
                filled: true
                symbol: "skip_previous"
                hint: Translation.tr("Previous")
                colBackground: "transparent"
                ink: root.ink
                onClicked: root.player?.previous()
            }
            PanelAction {
                symbolSize: 25
                filled: true
                symbol: root.player?.isPlaying ? "pause" : "play_arrow"
                hint: Translation.tr("Play / Pause")
                toggled: true
                buttonRadius: root.playing ? 17 : 24
                Behavior on buttonRadius { ImpulseMove {} }
                implicitWidth: 48
                implicitHeight: 48
                colBackgroundToggled: Impulse.media
                colBackgroundToggledHover: Qt.lighter(Impulse.media, 1.08)
                ink: Impulse.mediaInk
                onClicked: root.player?.togglePlaying()
            }
            PanelAction {
                symbolSize: 25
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
                text: StringUtils.friendlyTimeForSeconds(root.player?.position ?? 0)
                font.pixelSize: 12
                color: root.ink
            }
            StyledSlider {
                configuration: StyledSlider.Configuration.Wavy
                stopIndicatorValues: []
                highlightColor: root.ink
                handleColor: root.ink
                animateWave: Impulse.continuous && GlobalStates.sidebarRightOpen && root.playing
                enabled: !!root.player?.canSeek && root.player?.length > 0
                value: root.player?.length > 0 ? root.player.position / root.player.length : 0
                trackColor: Qt.alpha(root.ink, 0.25)
                tooltipContent: StringUtils.friendlyTimeForSeconds(value * (root.player?.length ?? 0))
                onMoved: if (root.player) root.player.position = value * root.player.length
            }
            ImpulseText {
                text: StringUtils.friendlyTimeForSeconds(root.player?.length ?? 0)
                font.pixelSize: 12
                color: root.ink
            }
        }
    }
}
