import qs.modules.common
import qs.modules.common.widgets
import qs.services
import qs
import qs.modules.common.functions

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris
import Quickshell.Hyprland

Item {
    id: root
    property bool borderless: Config.options.bar.borderless
    readonly property MprisPlayer activePlayer: MprisController.activePlayer
    readonly property string cleanedTitle: StringUtils.cleanMusicTitle(activePlayer?.trackTitle) || Translation.tr("No media")

    Layout.fillHeight: true
    implicitWidth: rowLayout.implicitWidth + rowLayout.spacing * 2
    implicitHeight: Appearance.sizes.barHeight

    Timer {
        running: root.visible && !!root.activePlayer?.isPlaying && root.activePlayer.length > 0
        interval: Config.options.resources.updateInterval
        repeat: true
        onTriggered: activePlayer?.positionChanged()
    }

    // Same press response as every button in the shell; this was a bare
    // MouseArea and gave none.
    scale: mediaMouseArea.pressed ? Appearance.animation.press.scale : 1.0
    Behavior on scale { animation: Appearance.animation.press.numberAnimation.createObject(this) }

    MouseArea {
        id: mediaMouseArea
        anchors.fill: parent
        acceptedButtons: Qt.MiddleButton | Qt.BackButton | Qt.ForwardButton | Qt.RightButton | Qt.LeftButton
        onClicked: (event) => {
            // No MPRIS player at all is normal (nothing playing); the widget
            // stays, the buttons must not throw on it.
            if (event.button === Qt.MiddleButton) {
                MprisController.togglePlaying();
            } else if (event.button === Qt.BackButton) {
                MprisController.previous();
            } else if (event.button === Qt.ForwardButton || event.button === Qt.RightButton) {
                MprisController.next();
            } else if (event.button === Qt.LeftButton) {
                GlobalStates.mediaControlsOpen = !GlobalStates.mediaControlsOpen
            }
        }
    }

    RowLayout { // Real content
        id: rowLayout

        spacing: Impulse.tightGap
        anchors.fill: parent

        ClippedFilledCircularProgress {
            id: mediaCircProg
            Layout.alignment: Qt.AlignVCenter
            lineWidth: Appearance.rounding.unsharpen
            value: activePlayer?.length > 0 ? Math.max(0, Math.min(1, activePlayer.position / activePlayer.length)) : 0
            implicitSize: 20
            colPrimary: Appearance.colors.colOnSecondaryContainer
            enableAnimation: false

            Item {
                anchors.centerIn: parent
                width: mediaCircProg.implicitSize
                height: mediaCircProg.implicitSize
                
                MaterialSymbol {
                    anchors.centerIn: parent
                    fill: 1
                    text: activePlayer?.isPlaying ? "pause" : "music_note"
                    iconSize: Appearance.font.pixelSize.normal
                    color: Appearance.colors.colOnSecondaryContainer
                }
            }
        }

        StyledText {
            visible: Config.options.bar.modules.mediaTitle && root.width >= 60
            // Used to also carry an explicit `width:` referencing
            // `CircularProgress.size` — CircularProgress is the component, not
            // an instance, so that property never existed and the binding
            // evaluated to NaN. Layout.fillWidth already sizes this; the dead
            // binding just fought it for which width won on any given frame.
            Layout.alignment: Qt.AlignVCenter
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight // Truncates the text on the right
            color: Appearance.colors.colOnLayer1
            text: `${cleanedTitle}${activePlayer?.trackArtist ? ' • ' + activePlayer.trackArtist : ''}`
        }

    }

}
