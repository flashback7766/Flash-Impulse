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
    Layout.minimumWidth: equalizer.implicitWidth + 8
    implicitWidth: now.implicitWidth + 8
    implicitHeight: 34
    buttonRadius: Impulse.controlRadius
    onClicked: GlobalStates.mediaControlsOpen = !GlobalStates.mediaControlsOpen
    middleClickAction: () => MprisController.togglePlaying()
    altAction: () => MprisController.next()
    RowLayout {
        id: now
        anchors.centerIn: parent
        width: Math.max(0, parent.width - 8)
        spacing: Impulse.gap
        Row {
            id: equalizer
            spacing: Impulse.textGap
            readonly property bool running: visible && !!track.player?.isPlaying && Impulse.continuous && !GlobalStates.screenLocked
            property real phase: 0
            property real gain: running ? 1 : 0
            Behavior on gain { ImpulseMove { time: 310 } }
            NumberAnimation on phase {
                running: equalizer.running
                from: 0
                to: 2 * Math.PI
                duration: 5400
                loops: Animation.Infinite
            }
            Repeater {
                model: [9, 15, 20, 9, 14]
                delegate: Rectangle {
                    required property int modelData
                    required property int index
                    // Integer harmonics meet at the same value and slope on wrap.
                    readonly property real wave: 0.55 + 0.3 * Math.sin(5 * equalizer.phase - index * 1.1)
                        + 0.15 * Math.sin(8 * equalizer.phase + index * 2.3)
                    width: 2
                    height: 4 + equalizer.gain * wave * (modelData - 4)
                    y: (20 - height) / 2
                    radius: 1
                    color: Impulse.accent
                }
            }
            Layout.preferredHeight: 20
        }
        ImpulseTrackText {
            visible: !!text && !track.narrow && Config.options.bar.modules.mediaTitle
            Layout.minimumWidth: 0
            Layout.fillWidth: true
            Layout.preferredWidth: Config.options.bar.mediaTitleWidth
            Layout.maximumWidth: Layout.preferredWidth
            text: StringUtils.cleanMusicTitle(track.player?.trackTitle) || ""
            weight: 600
        }
    }
    StyledToolTip { text: track.player?.trackTitle || Translation.tr("No media"); delay: 350 }
}
