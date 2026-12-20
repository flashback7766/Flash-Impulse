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
    radius: Impulse.cardRadius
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
        anchors.margins: Impulse.cardInset
        spacing: Impulse.textGap
        RowLayout {
            Layout.fillWidth: true
            spacing: Impulse.iconGap
            ClippingRectangle {
                Layout.preferredWidth: 52
                Layout.preferredHeight: 52
                radius: Impulse.smallRadius
                color: Impulse.field
                MaterialSymbol { anchors.centerIn: parent; text: "music_note"; iconSize: 26; color: Impulse.ink }
                // Keep the outgoing cover until the replacement has decoded.
                Image {
                    id: cover
                    anchors.fill: parent
                    source: root.player?.trackArtUrl ?? ""
                    retainWhileLoading: true
                    sourceSize: Qt.size(124, 124)
                    asynchronous: true
                    fillMode: Image.PreserveAspectCrop
                    onStatusChanged: if (status === Image.Ready && visible && Impulse.motion) dissolve.restart()
                    ImpulseMove { id: dissolve; target: cover; property: "opacity"; from: 0.45; to: 1; time: 310 }
                }
            }
            ColumnLayout {
                Layout.leftMargin: 7
                Layout.fillWidth: true
                spacing: Impulse.textGap
                ImpulseTrackText {
                    Layout.fillWidth: true
                    text: StringUtils.cleanMusicTitle(root.player?.trackTitle) || root.player?.identity || ""
                    weight: 680
                    size: 17
                }
                ImpulseTrackText {
                    Layout.fillWidth: true
                    text: root.player?.trackArtist ?? ""
                    size: 13
                    weight: 530
                    color: Impulse.muted
                }
            }
            PanelAction {
                symbolSize: 22
                filled: true
                enabled: MprisController.canGoPrevious
                symbol: "skip_previous"
                hint: Translation.tr("Previous")
                colBackground: "transparent"
                ink: root.ink
                onClicked: MprisController.previous()
            }
            ImpulseButton {
                implicitWidth: 38
                implicitHeight: 38
                enabled: MprisController.canTogglePlaying
                Accessible.name: Translation.tr("Play / Pause")
                colBackgroundHover: Impulse.field
                PlaybackGlyph { anchors.centerIn: parent; playing: root.playing }
                StyledToolTip { text: Translation.tr("Play / Pause") }
                onClicked: MprisController.togglePlaying()
            }
            PanelAction {
                symbolSize: 22
                filled: true
                enabled: MprisController.canGoNext
                symbol: "skip_next"
                hint: Translation.tr("Next")
                colBackground: "transparent"
                ink: root.ink
                onClicked: MprisController.next()
            }
        }
        RowLayout {
            Layout.fillWidth: true
            ImpulseText {
                Layout.minimumWidth: Math.max(38, implicitWidth)
                font.features: ({ "tnum": 1 })
                text: StringUtils.friendlyTimeForSeconds(root.player?.position ?? 0)
                font.pixelSize: 12
                color: root.ink
            }
            StyledSlider {
                configuration: StyledSlider.Configuration.S
                trackWidth: 3
                handleHeight: pressed ? 18 : hovered ? 16 : 12
                Behavior on handleHeight { ImpulseMove { time: 190 } }
                stopIndicatorValues: []
                highlightColor: pressed || hovered ? Impulse.accent : root.ink
                Behavior on highlightColor { ColorAnimation { duration: Impulse.ms(185) } }
                handleColor: root.ink
                animateWave: false
                enabled: !!root.player?.canSeek && root.player?.length > 0
                value: root.player?.length > 0 ? root.player.position / root.player.length : 0
                trackColor: Qt.alpha(root.ink, 0.25)
                tooltipContent: StringUtils.friendlyTimeForSeconds(value * (root.player?.length ?? 0))
                onMoved: if (enabled && root.player) root.player.position = value * root.player.length
            }
            ImpulseText {
                Layout.minimumWidth: Math.max(38, implicitWidth)
                font.features: ({ "tnum": 1 })
                horizontalAlignment: Text.AlignRight
                text: root.player?.length > 0 ? StringUtils.friendlyTimeForSeconds(root.player.length) : "–:––"
                font.pixelSize: 12
                color: root.ink
            }
        }
    }
}
