import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import qs.services

Item {
    id: root
    required property bool editing
    readonly property bool available: !!MprisController.activePlayer

    implicitWidth: 270
    implicitHeight: 130

    QtObject {
        id: track
        readonly property var player: MprisController.activePlayer
        readonly property string title: {
            if (!root.available) return Translation.tr("No media")
            return StringUtils.cleanMusicTitle(player?.trackTitle)
                || player?.identity || Translation.tr("Unknown title")
        }
        readonly property string subtitle: {
            if (!root.available) return Translation.tr("Nothing playing")
            return player?.trackArtist || player?.trackAlbum
                || player?.identity || Translation.tr("Unknown artist")
        }
        readonly property string art: player?.trackArtUrl ?? ""
        readonly property bool playing: player?.isPlaying ?? false
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Impulse.cardInset
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            spacing: Impulse.iconGap

            MaterialSymbol {
                text: "play_circle"
                iconSize: 15
                color: root.available ? Impulse.accent : Impulse.muted
                Layout.alignment: Qt.AlignVCenter
            }

            ImpulseText {
                Layout.fillWidth: true
                text: Translation.tr("Now playing")
                color: Impulse.muted
                font.pixelSize: 11
                font.letterSpacing: 0.6
                weight: 650
            }

            ImpulseText {
                visible: root.available
                text: track.playing ? Translation.tr("Playing") : Translation.tr("Paused")
                color: Impulse.muted
                font.pixelSize: 11
                weight: 530
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: Impulse.groupGap

            ClippingRectangle {
                Layout.preferredWidth: 44
                Layout.preferredHeight: 44
                Layout.alignment: Qt.AlignVCenter
                radius: Impulse.smallRadius
                color: Impulse.field

                MaterialSymbol {
                    anchors.centerIn: parent
                    text: "music_note"
                    iconSize: 22
                    color: Impulse.muted
                }

                Image {
                    anchors.fill: parent
                    source: track.art
                    visible: track.art.length > 0 && status === Image.Ready
                    asynchronous: true
                    sourceSize: Qt.size(88, 88)
                    fillMode: Image.PreserveAspectCrop
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: Impulse.textGap

                ImpulseText {
                    Layout.fillWidth: true
                    text: track.title
                    color: root.available ? Impulse.ink : Impulse.muted
                    font.pixelSize: 14
                    weight: 650
                }

                ImpulseText {
                    Layout.fillWidth: true
                    text: track.subtitle
                    color: Impulse.muted
                    font.pixelSize: 12
                    weight: 530
                }

                Item { Layout.fillHeight: true }

                RowLayout {
                    spacing: Impulse.gap

                    ImpulseButton {
                        id: previousButton
                        implicitWidth: 30
                        implicitHeight: 30
                        enabled: root.available && MprisController.canGoPrevious
                        Accessible.name: Translation.tr("Previous")
                        onClicked: MprisController.previous()

                        MaterialSymbol {
                            anchors.centerIn: parent
                            text: "skip_previous"
                            iconSize: 18
                            color: previousButton.enabled ? Impulse.ink : Impulse.muted
                        }
                    }

                    ImpulseButton {
                        id: playButton
                        implicitWidth: 34
                        implicitHeight: 34
                        enabled: root.available && MprisController.canTogglePlaying
                        colBackground: Impulse.warmTint
                        colBackgroundHover: Qt.alpha(Impulse.accent, 0.19)
                        Accessible.name: track.playing
                            ? Translation.tr("Pause") : Translation.tr("Play")
                        onClicked: MprisController.togglePlaying()

                        MaterialSymbol {
                            anchors.centerIn: parent
                            fill: 1
                            text: track.playing ? "pause" : "play_arrow"
                            iconSize: 20
                            color: playButton.enabled ? Impulse.accent : Impulse.muted
                        }
                    }

                    ImpulseButton {
                        id: nextButton
                        implicitWidth: 30
                        implicitHeight: 30
                        enabled: root.available && MprisController.canGoNext
                        Accessible.name: Translation.tr("Next")
                        onClicked: MprisController.next()

                        MaterialSymbol {
                            anchors.centerIn: parent
                            text: "skip_next"
                            iconSize: 18
                            color: nextButton.enabled ? Impulse.ink : Impulse.muted
                        }
                    }
                }
            }
        }
    }
}
