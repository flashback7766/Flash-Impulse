pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import qs.services

ImpulseButton {
    id: track
    required property bool narrow
    readonly property var player: MprisController.activePlayer
    implicitWidth: now.implicitWidth + 8
    implicitHeight: 34
    buttonRadius: 7
    onClicked: GlobalStates.mediaControlsOpen = !GlobalStates.mediaControlsOpen
    middleClickAction: () => player?.togglePlaying()
    altAction: () => player?.next()
    RowLayout {
        id: now
        anchors.centerIn: parent
        spacing: 9
        Row {
            spacing: 2
            Repeater {
                model: [9, 15, 20, 9, 14]
                delegate: Rectangle {
                    required property int modelData
                    required property int index
                    readonly property int beat: 410 + (index * 83) % 205
                    property real amplitude: 0
                    readonly property bool dancing: visible && !!track.player?.isPlaying && Impulse.continuous && !GlobalStates.screenLocked
                    SequentialAnimation on amplitude {
                        running: dancing
                        loops: Animation.Infinite
                        NumberAnimation { to: 1; duration: beat; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 0; duration: beat + 40; easing.type: Easing.InOutSine }
                    }
                    width: 2
                    height: dancing ? 5 + amplitude * (4 + modelData * 0.25) : track.player?.isPlaying ? modelData : 4
                    Behavior on height { enabled: !dancing; ImpulseMove { time: 180 } }
                    y: (20 - height) / 2
                    radius: 2
                    color: Impulse.accent
                }
            }
            Layout.preferredHeight: 20
        }
        ImpulseText {
            visible: !!text && !track.narrow && Config.options.bar.modules.mediaTitle
            Layout.preferredWidth: Math.min(146, Config.options.bar.mediaTitleWidth)
            Layout.maximumWidth: Layout.preferredWidth
            text: StringUtils.cleanMusicTitle(track.player?.trackTitle) || ""
            weight: 600
        }
    }
    StyledToolTip { text: track.player?.trackTitle || Translation.tr("No media"); delay: 350 }
}
