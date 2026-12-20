pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs
import qs.services
import qs.modules.common
import qs.modules.common.models
import qs.modules.common.widgets

Row {
    id: root
    required property real available
    readonly property var prefs: Config.options.bar.workspaces
    readonly property real cell: Math.min(31, Math.max(14, Math.floor((available - 14) / Math.max(1, workspaces.shownCount))))
    spacing: 0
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
            width: root.cell + (current ? 14 : 0)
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
            onWheel: event => Hyprland.dispatch(event.angleDelta.y < 0 ? 'hl.dsp.focus({workspace = "r+1"})' : 'hl.dsp.focus({workspace = "r-1"})')
            Rectangle {
                anchors.centerIn: parent
                width: parent.width - 3
                height: 27
                radius: 14
                color: cellArea.current ? Impulse.warm : cellArea.containsMouse ? Impulse.field : "transparent"
            }
            ImpulseText {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: cellArea.occupied && !cellArea.current ? -2 : 0
                text: cellArea.current && workspaces.specialWorkspace?.id < 0 ? "✦" : root.prefs.numberMap[cellArea.number - 1] || String(cellArea.number)
                font.family: root.prefs.useNerdFont ? Appearance.font.family.iconNerd : Appearance.font.family.main
                font.pixelSize: 14
                weight: cellArea.current ? 755 : 620
                color: cellArea.current ? Impulse.warmInk : cellArea.occupied ? Impulse.ink : Impulse.muted
            }
            Rectangle {
                visible: cellArea.occupied && !cellArea.current
                anchors.horizontalCenter: parent.horizontalCenter
                y: 26
                width: 3
                height: 3
                radius: 2
                color: Impulse.accent
            }
            StyledToolTip {
                text: workspaces.biggestWindow[cellArea.index]?.class || Translation.tr("Workspace") + " " + cellArea.number
                extraVisibleCondition: cellArea.containsMouse
                delay: 450
            }
        }
    }
}
