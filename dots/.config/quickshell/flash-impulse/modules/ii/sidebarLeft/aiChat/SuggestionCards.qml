pragma ComponentBehavior: Bound

import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts
import Quickshell
import "suggestionPool.js" as SuggestionPool

/**
 * What to ask, on an empty chat.
 *
 * A blank box with a list of keyboard shortcuts tells you how to operate the
 * thing but not what it's for. These are the questions this assistant is
 * unusually good at — it can read the machine it runs on — so they double as a
 * statement of what makes it different from a browser tab.
 */
ColumnLayout {
    id: root

    signal picked(string prompt)

    spacing: 0
    property int limit: 4

    // What the machine is currently in a position to complain about. Read from
    // state the shell already keeps, so opening an empty chat costs nothing.
    function currentContext() {
        const hour = new Date().getHours();
        const windows = HyprlandData.windowList?.length ?? 0;
        return {
            batteryLow: (Battery.available ?? false) && (Battery.isLow ?? false) && !(Battery.isCharging ?? false),
            batteryCharging: (Battery.available ?? false) && (Battery.isCharging ?? false),
            memoryHigh: (ResourceUsage.memoryUsedPercentage ?? 0) > 0.85,
            swapUsed: (ResourceUsage.swapUsedPercentage ?? 0) > 0.15,
            updatesPending: (Updates.available ?? false) && (Updates.count ?? 0) > 0,
            multiMonitor: (Quickshell.screens?.length ?? 1) > 1,
            audioMuted: Audio.sink?.audio?.muted ?? false,
            networkDown: !(Network.wifi || Network.ethernet),
            manyWindows: windows > 12,
            morning: hour >= 5 && hour < 11,
            night: hour >= 22 || hour < 5
        };
    }

    // Re-rolled whenever the empty chat comes back into view, not on every
    // binding change — a set that reshuffled under the pointer would be worse
    // than one that never changes.
    property var suggestions: []
    function reroll() {
        root.suggestions = SuggestionPool.pick(root.currentContext(), 4,
            Ai.promptProfileInfo.cardCategories);
    }
    Component.onCompleted: root.reroll()

    // Re-rolled when the sidebar comes back, and when a new chat clears the
    // board. Not on every binding change: a set that reshuffled under the
    // pointer would be worse than one that never changes.
    Connections {
        target: GlobalStates
        function onSidebarLeftOpenChanged() {
            if (GlobalStates.sidebarLeftOpen) root.reroll();
        }
    }
    Connections {
        target: Ai
        function onChatOpened() { root.reroll(); }
        // Switching from Code & Linux to CTF & reversing mid-session should
        // offer CTF cards, not leave the previous persona's picks sitting there.
        function onPromptProfileChanged() { root.reroll(); }
    }

    Repeater {
        model: root.suggestions.slice(0, root.limit)
        delegate: ImpulseButton {
            id: row
            required property var modelData
            required property int index
            Layout.fillWidth: true
            implicitHeight: Math.max(48, label.implicitHeight + Impulse.panelInset)
            Accessible.name: label.text
            colBackgroundHover: Impulse.surface
            // Prefill the composer. A suggestion may describe a system change,
            // so users get a chance to review the full prompt before sending.
            onClicked: root.picked(Translation.tr(modelData.prompt))
            contentItem: RowLayout {
                spacing: Impulse.groupGap
                MaterialSymbol {
                    Layout.leftMargin: Impulse.controlInset
                    iconSize: 19
                    color: row.hovered ? Impulse.accent : Impulse.muted
                    text: row.modelData.icon
                    Behavior on color { ColorAnimation { duration: Impulse.ms(115) } }
                }
                ImpulseText {
                    id: label
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    text: Translation.tr(row.modelData.label)
                }
                MaterialSymbol {
                    Layout.rightMargin: Impulse.controlInset
                    iconSize: 16
                    text: "north_west"
                    color: row.hovered ? Impulse.accent : Impulse.muted
                    rotation: row.hovered ? 90 : 0
                    Behavior on rotation { ImpulseMove { time: 180 } }
                }
            }
            Rectangle {
                visible: row.index > 0 && !row.hovered
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: Impulse.controlInset
                anchors.rightMargin: Impulse.controlInset
                height: 1
                color: Impulse.line
            }
            property real arrival: 0
            opacity: Impulse.motion ? arrival : 1
            transform: Translate { y: 7 * (1 - row.opacity) }
            SequentialAnimation {
                running: true
                PauseAnimation { duration: Impulse.ms(45 + row.index * 32) }
                ImpulseMove { target: row; property: "arrival"; to: 1; time: 200 }
            }
        }
    }
}
