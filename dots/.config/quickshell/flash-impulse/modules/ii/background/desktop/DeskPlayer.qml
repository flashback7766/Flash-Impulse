pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import qs.modules.ii.sidebarRight as Sidebar
import qs.services

DeskSurface {
    id: root
    implicitWidth: 270
    implicitHeight: 130
    readonly property var player: MprisController.activePlayer
    readonly property bool available: !!player
    readonly property bool playing: !!player?.isPlaying
    readonly property bool stacked: settings.cover && height >= 228 && (settings.arrangement === 2 || !settings.arrangement && width < 1.25 * height)
    readonly property bool sideControls: !stacked && width >= 498 && width > 3 * height
    readonly property bool hasTimeline: settings.progress && available && player.length > 0
        && (stacked ? height >= 316 : (sideControls || height >= 158 && width >= 326))
    readonly property int space: Math.max(Impulse.groupGap, gap * 1.6)
    readonly property int trackHeight: hasTimeline ? 28 : 0

    Timer {
        interval: 1000
        running: root.hasTimeline && root.playing && root.visible && !root.editing
        repeat: true
        onTriggered: root.player?.positionChanged()
    }

    component PlaybackButton: ImpulseButton {
        implicitHeight: root.controlSize
        implicitWidth: root.controlSize
        StyledToolTip { text: parent.Accessible.name }
    }

    Item {
        id: content
        anchors.fill: parent
        anchors.margins: root.inset

        ClippingRectangle {
            id: sleeve
            visible: root.settings.cover
            width: !visible ? 0 : Math.max(0, Math.floor(root.stacked
                ? Math.min(content.width * 0.9, content.height - details.height - root.space, 368)
                : Math.min(content.width * 0.41, content.height, 368)))
            height: width
            x: root.stacked ? Math.round((content.width - width) / 2) : 0
            y: Math.round((content.height - height - (root.stacked ? root.space + details.height : 0)) / 2)
            radius: Impulse.cardRadius
            color: "transparent"

            // A record works both as the empty editor preview and as fallback
            // artwork when the player has no cover.
            Rectangle {
                anchors.fill: parent
                visible: cover.status !== Image.Ready
                color: "#222427"
                radius: width / 2
                Repeater {
                    model: 5
                    Rectangle {
                        required property int index
                        anchors.centerIn: parent
                        width: parent.width * (0.92 - index * 0.105)
                        height: width
                        radius: width / 2
                        color: index % 2 ? "#222427" : "#2e3033"
                    }
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width * 0.37
                    height: width
                    radius: width / 2
                    color: root.highlight
                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.max(4, parent.width * 0.16)
                        height: width
                        radius: width / 2
                        color: "#222427"
                    }
                }
            }
            Image {
                id: cover
                anchors.fill: parent
                source: root.settings.cover ? (root.player?.trackArtUrl ?? "") : ""
                asynchronous: true
                retainWhileLoading: true
                sourceSize: Qt.size(384, 384)
                fillMode: Image.PreserveAspectCrop
                onStatusChanged: if (status === Image.Ready && visible && Impulse.motion) reveal.restart()
                ImpulseMove { id: reveal; target: cover; property: "opacity"; from: 0.35; to: 1; time: 250 }
            }
        }

        ColumnLayout {
            id: details
            x: root.stacked || !root.settings.cover ? 0 : sleeve.width + root.space
            width: content.width - x
            y: root.stacked ? sleeve.y + sleeve.height + root.space : Math.round((content.height - height) / 2)
            spacing: root.gap
            RowLayout {
                Layout.fillWidth: true
                spacing: root.gap
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: Impulse.textGap
                    DeskText {
                        widget: root
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: root.available ? StringUtils.cleanMusicTitle(root.player?.trackTitle)
                            || root.player.identity || Translation.tr("Unknown title") : Translation.tr("Media player")
                        font.pixelSize: root.titleSize
                        weight: 680
                        horizontalAlignment: root.stacked ? Text.AlignHCenter : Text.AlignLeft
                        animateChange: root.available && root.visible
                    }
                    DeskText {
                        widget: root
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        visible: !root.available || root.settings.artist
                        text: root.available ? root.player?.trackArtist || root.player?.trackAlbum
                            || root.player?.identity || Translation.tr("Unknown artist")
                            : root.settings.keepIdle ? Translation.tr("Nothing playing") : Translation.tr("Appears during playback")
                        font.pixelSize: root.available ? root.bodySize : root.captionSize
                        color: root.muted
                        wrapMode: root.available ? Text.NoWrap : Text.Wrap
                        maximumLineCount: root.available ? 1 : 2
                        horizontalAlignment: root.stacked ? Text.AlignHCenter : Text.AlignLeft
                        animateChange: root.available && root.visible
                    }
                }
                Loader {
                    active: root.settings.controls && root.available && root.sideControls
                    visible: active
                    sourceComponent: controls
                }
            }
            RowLayout {
                id: timeline
                visible: root.hasTimeline
                Layout.fillWidth: true
                Layout.preferredHeight: root.trackHeight
                spacing: Impulse.gap
                DeskText {
                    widget: root
                    visible: details.width >= 180
                    font.pixelSize: root.captionSize
                    font.features: ({ "tnum": 1 })
                    color: root.muted
                    text: StringUtils.friendlyTimeForSeconds(root.player?.position ?? 0)
                }
                StyledSlider {
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.trackHeight
                    configuration: StyledSlider.Configuration.S
                    from: 0
                    to: 1
                    trackWidth: 4
                    handleHeight: enabled ? (pressed || hovered ? 18 : 12) : 0
                    handleMargins: enabled ? 3 : 0
                    stopIndicatorValues: []
                    trackColor: Qt.alpha(root.ink, 0.18)
                    highlightColor: root.accent
                    tooltipContent: StringUtils.friendlyTimeForSeconds(value * (root.player?.length ?? 0))
                    enabled: !!root.player?.canSeek && !root.editing
                    value: root.player?.length > 0 ? root.player.position / root.player.length : 0
                    onMoved: if (enabled && root.player) root.player.position = value * root.player.length
                }
                DeskText {
                    widget: root
                    visible: details.width >= 180
                    font.pixelSize: root.captionSize
                    font.features: ({ "tnum": 1 })
                    color: root.muted
                    text: StringUtils.friendlyTimeForSeconds(root.player?.length ?? 0)
                }
            }
            Loader {
                active: root.settings.controls && root.available && !root.sideControls
                visible: active
                Layout.alignment: root.stacked ? Qt.AlignHCenter : Qt.AlignLeft
                sourceComponent: controls
            }
        }
    }

    Component {
        id: controls
        Row {
            spacing: Impulse.tightGap
            PlaybackButton {
                enabled: MprisController.canGoPrevious && !root.editing
                Accessible.name: Translation.tr("Previous")
                onClicked: MprisController.previous()
                MaterialSymbol { anchors.centerIn: parent; text: "skip_previous"; fill: 1; iconSize: 22; color: root.ink }
            }
            PlaybackButton {
                enabled: MprisController.canTogglePlaying && !root.editing
                Accessible.name: root.playing ? Translation.tr("Pause") : Translation.tr("Play")
                colBackground: root.settings.accent ? Qt.alpha(root.accent, 0.17) : Impulse.warmTint
                colBackgroundHover: Qt.alpha(root.accent, 0.23)
                onClicked: MprisController.togglePlaying()
                Sidebar.PlaybackGlyph { anchors.centerIn: parent; playing: root.playing; ink: root.accent }
            }
            PlaybackButton {
                enabled: MprisController.canGoNext && !root.editing
                Accessible.name: Translation.tr("Next")
                onClicked: MprisController.next()
                MaterialSymbol { anchors.centerIn: parent; text: "skip_next"; fill: 1; iconSize: 22; color: root.ink }
            }
        }
    }
}
