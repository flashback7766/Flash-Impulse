pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs
import qs.services
import qs.modules.common
import qs.modules.common.models
import qs.modules.common.widgets

Item {
    id: root
    required property real available
    readonly property var prefs: Config.options.bar.workspaces
    readonly property real cell: Math.min(32, Math.max(14, Math.floor(available / Math.max(1, workspaces.shownCount))))
    // The leading edge reaches the target first. The trailing edge follows
    // the same destination even if several wheel events arrive in one frame.
    readonly property real destination: (workspaces.activeWorkspace - 1) % Math.max(1, workspaces.shownCount)
    property real leading: destination
    property real trailing: destination
    Behavior on leading {
        enabled: Impulse.motion
        SmoothedAnimation { duration: Impulse.ms(220); velocity: -1; reversingMode: SmoothedAnimation.Immediate }
    }
    Behavior on trailing {
        enabled: Impulse.motion
        SmoothedAnimation { duration: Impulse.ms(340); velocity: -1; reversingMode: SmoothedAnimation.Immediate }
    }
    implicitWidth: cell * workspaces.shownCount
    implicitHeight: 34
    Rectangle {
        readonly property real extent: Math.min(root.cell * 1.25, Math.abs(root.leading - root.trailing) * root.cell)
        readonly property real center: (root.leading + 0.5) * root.cell
        readonly property real resting: Math.min(root.cell - 2, 18)
        x: center - resting / 2 - (root.leading >= root.trailing ? extent : 0)
        width: resting + extent
        y: 30
        height: 2
        radius: 1
        z: 1
        color: Impulse.accent
        visible: workspaces.shownCount > 0
    }
    WorkspaceWheel { id: wheelSteps }
    WorkspaceModel {
        id: workspaces
        monitor: Hyprland.monitorFor(root.QsWindow.window?.screen)
    }
    Repeater {
        model: workspaces.shownCount
        delegate: MouseArea {
            id: cellArea
            required property int index
            readonly property int number: workspaces.getWorkspaceIdAt(index)
            readonly property bool current: number === workspaces.activeWorkspace
            readonly property bool occupied: workspaces.occupied[index] ?? false
            x: index * root.cell
            width: root.cell
            height: 34
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
            onClicked: event => {
                if (event.button === Qt.RightButton) GlobalStates.overviewOpen = !GlobalStates.overviewOpen
                else if (event.button === Qt.MiddleButton) Hyprland.dispatch('hl.dsp.workspace.toggle_special("dropdown")')
                else if (workspaces.specialWorkspace?.id < 0)
                    Hyprland.dispatch("hl.dsp.workspace.toggle_special(" + JSON.stringify(workspaces.specialWorkspaceName) + ")")
                else Hyprland.dispatch("hl.dsp.focus({workspace = " + number + "})")
            }
            onPressAndHold: event => {
                if (event.button === Qt.LeftButton) GlobalStates.overviewOpen = !GlobalStates.overviewOpen
                else event.accepted = false
            }
            onWheel: event => wheelSteps.scroll(event)
            Rectangle {
                anchors.centerIn: parent
                width: parent.width - 3
                height: 27
                radius: Impulse.smallRadius
                color: Impulse.field
                opacity: cellArea.pressed ? 1 : cellArea.containsMouse ? 0.55 : 0
                Behavior on opacity { ImpulseMove { time: 110 } }
            }
            readonly property string appClass: workspaces.biggestWindow[index]?.class ?? ""
            readonly property bool reveal: GlobalStates.workspaceShowNumbers || containsMouse || GlobalStates.screenLocked
            readonly property bool showApp: !reveal && root.prefs.showAppIcons && !!appClass && root.cell >= 22 && !(current && workspaces.specialWorkspace?.id < 0)
            WorkspaceGlyph {
                anchors.fill: parent
                icon: cellArea.showApp ? Quickshell.iconPath(AppSearch.guessIcon(cellArea.appClass), "application-x-executable") : ""
                caption: cellArea.current && workspaces.specialWorkspace?.id < 0 ? "✦"
                    : !cellArea.reveal && !root.prefs.alwaysShowNumbers ? "•"
                    : root.prefs.numberMap[cellArea.number - 1] || String(cellArea.number)
                nerdFont: root.prefs.useNerdFont
                monochrome: root.prefs.monochromeIcons
                iconInk: cellArea.current ? Impulse.accent : Impulse.ink
                ink: cellArea.current ? Impulse.accent : cellArea.occupied ? Impulse.ink : Impulse.muted
            }
            Rectangle {
                opacity: cellArea.occupied && !cellArea.current ? 1 : 0
                Behavior on opacity { ImpulseMove { time: 125 } }
                anchors.horizontalCenter: parent.horizontalCenter
                y: 30
                width: 3
                height: 2
                radius: 1
                color: Impulse.muted
            }
            StyledToolTip {
                text: workspaces.biggestWindow[cellArea.index]?.class || Translation.tr("Workspace") + " " + cellArea.number
                extraVisibleCondition: cellArea.containsMouse
                delay: 450
            }
        }
    }
}
