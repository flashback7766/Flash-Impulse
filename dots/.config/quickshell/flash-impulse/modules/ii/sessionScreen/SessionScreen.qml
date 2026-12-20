import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: root
    readonly property var focusedScreen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]

    /**
     * 0 shut, 1 open, and everything in between while it moves.
     *
     * Lives out here rather than inside the window so the window can stay
     * mapped for the whole of the closing animation — the menu used to blink
     * out of existence the instant it was dismissed, because the Loader tracked
     * sessionOpen directly.
     *
     * Deliberately linear. The easing is applied per element instead, because
     * the eight buttons come in staggered: with the curve baked in here, an
     * offset measured against reveal lands wherever the curve happens to be
     * steep, and the cascade collapses into everything arriving at once.
     */
    property real reveal: GlobalStates.sessionOpen ? 1 : 0
    Behavior on reveal {
        NumberAnimation {
            duration: Impulse.ms(GlobalStates.sessionOpen ? 380 : 200)
            easing.type: Easing.Linear
        }
    }

    // Fast out of the gate, settling at the end — for the way in, and equally
    // for the way out, where reveal runs backwards and this holds near 1 for a
    // moment before dropping away.
    function decel(t: real): real {
        const c = Math.max(0, Math.min(1, t));
        return 1 - Math.pow(1 - c, 3);
    }

    // Forget the origin once it is fully shut, not the moment it is dismissed:
    // clearing it while the reveal is still shrinking would snap the circle to
    // the centre mid-animation. After this, an open with no position of its own
    // correctly gets the centre again.
    onRevealChanged: {
        if (root.reveal <= 0.001 && !GlobalStates.sessionOpen) {
            GlobalStates.sessionOriginX = -1;
            GlobalStates.sessionOriginY = -1;
        }
    }

    Loader {
        id: sessionLoader
        active: GlobalStates.sessionOpen || root.reveal > 0.001
        onActiveChanged: {
            if (sessionLoader.active)
                SessionWarnings.refresh();
        }

        Connections {
            target: GlobalStates
            function onScreenLockedChanged() {
                if (GlobalStates.screenLocked) {
                    GlobalStates.sessionOpen = false;
                }
            }
        }

        sourceComponent: PanelWindow { // Session menu
            id: sessionRoot
            visible: sessionLoader.active

            function hide() {
                GlobalStates.sessionOpen = false;
            }

            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "quickshell:session"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: GlobalStates.sessionOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            mask: Region { item: GlobalStates.sessionOpen ? sessionMouseArea : null }
            // Nothing here: the dim is a shape below, so that the compositor's
            // blur — which it applies wherever this surface is opaque enough —
            // grows with the shape instead of hitting the whole screen at once.
            color: "transparent"

            readonly property real shapeProgress: root.decel(root.reveal)

            // Where the reveal grows from. A keybind has no position and gets
            // the centre; the sidebar's power button hands over its own, so the
            // menu comes out of the thing that was pressed.
            readonly property bool hasOrigin: GlobalStates.sessionOriginX >= 0 && GlobalStates.sessionOriginY >= 0
            readonly property real originX: hasOrigin ? GlobalStates.sessionOriginX : width / 2
            readonly property real originY: hasOrigin ? GlobalStates.sessionOriginY : height / 2

            function appearAt(index) {
                const start = index * 0.04;
                return root.decel((root.reveal - start) / 0.72);
            }

            anchors {
                top: true
                left: true
                right: true
            }

            screen: root.focusedScreen
            implicitHeight: screen?.height ?? 1

            // The dim, as a circle wide enough to swallow the corners, opening
            // from the origin. Its alpha never animates — it is the size that
            // does — so every pixel it covers is over the blur threshold and
            // the blur front travels with the edge.
            Rectangle {
                id: dimShape
                // Sized from the origin's distance to the furthest corner, not
                // from the screen diagonal: those are the same number only when
                // the origin is the centre. Opening from the right edge with a
                // diagonal-sized circle would leave the far corners uncovered.
                readonly property real diameter: {
                    const ox = sessionRoot.originX;
                    const oy = sessionRoot.originY;
                    const w = sessionRoot.width;
                    const h = sessionRoot.height;
                    const dist = (x, y) => Math.sqrt(x * x + y * y);
                    return Math.ceil(2 * Math.max(dist(ox, oy), dist(w - ox, oy), dist(ox, h - oy), dist(w - ox, h - oy)));
                }
                x: sessionRoot.originX - diameter / 2
                y: sessionRoot.originY - diameter / 2
                implicitWidth: diameter
                implicitHeight: diameter
                radius: diameter / 2
                scale: sessionRoot.shapeProgress
                // Not quite opaque: the blur behind is worth seeing a little of,
                // and it is what tells you the desktop is still there.
                color: Qt.alpha(Impulse.base, 0.89)
            }

            MouseArea {
                id: sessionMouseArea
                anchors.fill: parent
                onClicked: {
                    sessionRoot.hide();
                }
            }

            readonly property var actions: [
                { title: Translation.tr("Lock"), icon: "lock", run: () => Session.lock() },
                { title: Translation.tr("Sleep"), icon: "dark_mode", run: () => Session.suspend() },
                { title: Translation.tr("Logout"), icon: "logout", confirm: true, run: () => Session.logout() },
                { title: Translation.tr("Task Manager"), icon: "browse_activity", run: () => Session.launchTaskManager() },
                { title: Translation.tr("Hibernate"), icon: "downloading", run: () => Session.hibernate() },
                { title: Translation.tr("Shutdown"), icon: "power_settings_new", confirm: true, run: () => Session.poweroff() },
                { title: Translation.tr("Reboot"), icon: "restart_alt", confirm: true, run: () => Session.reboot() },
                { title: Translation.tr("Reboot to firmware settings"), icon: "settings_applications", confirm: true, run: () => Session.rebootToFirmware() }
            ]
            property int pending: -1
            property int lastChoice: 0
            readonly property bool confirming: pending >= 0

            function select(index) {
                if (!GlobalStates.sessionOpen || GlobalStates.screenLocked || confirming)
                    return;
                if (actions[index].confirm) {
                    confirmationGuard.restart();
                    lastChoice = index;
                    pending = index;
                    cancel.forceActiveFocus(Qt.TabFocusReason);
                } else {
                    hide();
                    actions[index].run();
                }
            }
            Timer { id: confirmationGuard; interval: 260 }
            function restore(index) {
                pending = -1;
                buttons.itemAt(index)?.forceActiveFocus(Qt.TabFocusReason);
            }
            Component.onCompleted: restore(0)
            Connections {
                target: GlobalStates
                function onSessionOpenChanged() {
                    if (GlobalStates.sessionOpen)
                        sessionRoot.restore(0);
                }
            }

            Rectangle {
                id: panel
                anchors.centerIn: parent
                width: Math.min(664, parent.width - 28)
                height: column.implicitHeight + 32
                radius: Impulse.panelRadius
                color: Impulse.base
                border.color: Impulse.line
                opacity: sessionRoot.shapeProgress
                transform: Translate { y: 12 * (1 - sessionRoot.shapeProgress) }
                MouseArea { anchors.fill: parent }
                Keys.onEscapePressed: event => {
                    if (!event.isAutoRepeat) {
                        if (sessionRoot.confirming)
                            sessionRoot.restore(sessionRoot.pending);
                        else
                            sessionRoot.hide();
                    }
                }

                ColumnLayout {
                    id: column
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: Impulse.panelInset }
                    spacing: Impulse.groupGap
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Impulse.gap
                        MaterialSymbol { text: "power_settings_new"; color: Impulse.accent; iconSize: 23 }
                        ImpulseText {
                            Layout.fillWidth: true
                            text: Translation.tr("Session")
                            font.pixelSize: 18
                            weight: 680
                        }
                        ImpulseButton {
                            Layout.preferredWidth: 40
                            Layout.preferredHeight: 40
                            Accessible.name: Translation.tr("Close")
                            toggled: visualFocus
                            contentItem: MaterialSymbol {
                                text: "close"
                                iconSize: 21
                                color: Impulse.muted
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                            onClicked: sessionRoot.hide()
                        }
                    }
                    Item {
                        Layout.fillWidth: true
                        readonly property int gridHeight: grid.rows * grid.cellHeight + (grid.rows - 1) * 8
                        property real bodyHeight: sessionRoot.confirming ? Math.min(gridHeight, 206) : gridHeight
                        Behavior on bodyHeight { ImpulseMove { time: 205 } }
                        Layout.preferredHeight: bodyHeight
                        clip: true
                        GridLayout {
                            id: grid
                            HoverHandler { id: onGrid; acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad }
                            width: parent.width
                            height: parent.gridHeight
                            columns: panel.width < 570 && sessionRoot.height > 480 ? 2 : 4
                            rows: 8 / columns
                            columnSpacing: Impulse.gap
                            rowSpacing: Impulse.gap
                            readonly property int cellHeight: Math.min(110, Math.max(62, Math.floor((sessionRoot.height - 148 - warnings.implicitHeight) / rows)))
                            enabled: !sessionRoot.confirming
                            opacity: enabled ? 1 : 0
                            visible: enabled || opacity > 0
                            Behavior on opacity { ImpulseMove { time: 115 } }
                            Repeater {
                                id: buttons
                                model: sessionRoot.actions
                                delegate: SessionActionButton {
                                    required property var modelData
                                    required property int index
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 1
                                    Layout.preferredHeight: grid.cellHeight
                                    Layout.minimumWidth: 0
                                    buttonText: modelData.title
                                    buttonIcon: modelData.icon
                                    pointerInGroup: onGrid.hovered && !visualFocus
                                    appear: sessionRoot.appearAt(index)
                                    onClicked: sessionRoot.select(index)
                                    KeyNavigation.right: index % grid.columns < grid.columns - 1 ? buttons.itemAt(index + 1) : null
                                    KeyNavigation.left: index % grid.columns ? buttons.itemAt(index - 1) : null
                                    KeyNavigation.up: index >= grid.columns ? buttons.itemAt(index - grid.columns) : null
                                    KeyNavigation.down: index < 8 - grid.columns ? buttons.itemAt(index + grid.columns) : null
                                }
                            }
                        }
                        ColumnLayout {
                            anchors.centerIn: parent
                            width: Math.min(400, parent.width)
                            enabled: sessionRoot.confirming
                            opacity: enabled ? 1 : 0
                            visible: enabled || opacity > 0
                            Behavior on opacity { ImpulseMove { time: 160 } }
                            spacing: Impulse.groupGap
                            ImpulseText {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                color: Impulse.muted
                                text: Translation.tr("Unsaved changes may be lost.")
                                wrapMode: Text.Wrap
                            }
                            RowLayout {
                                spacing: Impulse.gap
                                HoverHandler { id: onConfirmation; acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad }
                                SessionActionButton {
                                    id: cancel
                                    pointerInGroup: onConfirmation.hovered && !visualFocus
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: grid.cellHeight
                                    buttonIcon: "close"
                                    buttonText: Translation.tr("Cancel")
                                    KeyNavigation.right: confirm
                                    onClicked: sessionRoot.restore(sessionRoot.pending)
                                }
                                SessionActionButton {
                                    id: confirm
                                    pointerInGroup: onConfirmation.hovered && !visualFocus
                                    property bool rejectTap: false
                                    onPressed: rejectTap = confirmationGuard.running
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: grid.cellHeight
                                    buttonIcon: sessionRoot.actions[sessionRoot.lastChoice]?.icon ?? ""
                                    buttonText: sessionRoot.actions[sessionRoot.lastChoice]?.title ?? ""
                                    KeyNavigation.left: cancel
                                    onClicked: {
                                        if ((!keyboardActivation && rejectTap) || !GlobalStates.sessionOpen || !sessionRoot.confirming || GlobalStates.screenLocked)
                                            return;
                                        const action = sessionRoot.actions[sessionRoot.pending];
                                        sessionRoot.hide();
                                        action.run();
                                    }
                                }
                            }
                        }
                    }
                    ImpulseText {
                        id: warnings
                        Layout.fillWidth: true
                        color: Impulse.accent
                        wrapMode: Text.Wrap
                        visible: text.length > 0
                        text: [
                            SessionWarnings.downloadRunning ? Translation.tr("There might be a download in progress. Check your Downloads folder.") : "",
                            SessionWarnings.packageManagerRunning ? Translation.tr("Your package manager is running") : ""
                        ].filter(Boolean).join("\n")
                    }
                }
            }
        }
    }

    IpcHandler {
        target: "session"

        function toggle(): void {
            if (!GlobalStates.sessionOpen)
                root.clearOrigin();
            GlobalStates.sessionOpen = !GlobalStates.sessionOpen;
        }

        function close(): void {
            GlobalStates.sessionOpen = false;
        }

        function open(): void {
            root.clearOrigin();
            GlobalStates.sessionOpen = true;
        }
    }

    // A keybind has no position on screen to come out of, so it says so rather
    // than inheriting wherever the last click happened to be.
    function clearOrigin(): void {
        GlobalStates.sessionOriginX = -1;
        GlobalStates.sessionOriginY = -1;
    }

    GlobalShortcut {
        name: "sessionToggle"
        description: "Toggles session screen on press"

        onPressed: {
            if (!GlobalStates.sessionOpen)
                root.clearOrigin();
            GlobalStates.sessionOpen = !GlobalStates.sessionOpen;
        }
    }

    GlobalShortcut {
        name: "sessionOpen"
        description: "Opens session screen on press"

        onPressed: {
            root.clearOrigin();
            GlobalStates.sessionOpen = true;
        }
    }

    GlobalShortcut {
        name: "sessionClose"
        description: "Closes session screen on press"

        onPressed: {
            GlobalStates.sessionOpen = false;
        }
    }
}
