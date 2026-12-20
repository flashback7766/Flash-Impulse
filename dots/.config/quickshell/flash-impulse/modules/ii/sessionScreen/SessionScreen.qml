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
        active: root.reveal > 0.001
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
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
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

            /**
             * Where each button is in the cascade.
             *
             * One shared progress value read at eight offsets, rather than eight
             * timers: the grid fills in from the top-left instead of every
             * button landing on the same frame. Only on the way in — leaving,
             * they go together, because a cascade in reverse reads as the menu
             * struggling to close rather than as choreography.
             */
            function appearAt(index) {
                if (!GlobalStates.sessionOpen)
                    return root.decel(root.reveal);
                const start = (index / 7) * 0.45;
                return root.decel((root.reveal - start) / 0.55);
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

            ColumnLayout { // Content column
                id: contentColumn
                anchors.centerIn: parent
                spacing: 15

                // A beat behind the dim, so the panel arrives onto a surface that
                // is already there rather than racing it.
                readonly property real progress: GlobalStates.sessionOpen ? root.decel((root.reveal - 0.12) / 0.88) : root.decel(root.reveal)

                opacity: progress
                transform: Translate { y: (1 - contentColumn.progress) * 18 }

                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Escape) {
                        sessionRoot.hide();
                    }
                }

                ColumnLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 0
                    StyledText {
                        // Title
                        Layout.alignment: Qt.AlignHCenter
                        horizontalAlignment: Text.AlignHCenter
                        font {
                            family: Appearance.font.family.title
                            pixelSize: Appearance.font.pixelSize.title
                            variableAxes: Appearance.font.variableAxes.title
                        }
                        text: Translation.tr("Session")
                    }

                    StyledText {
                        // Small instruction
                        Layout.alignment: Qt.AlignHCenter
                        horizontalAlignment: Text.AlignHCenter
                        font.pixelSize: Appearance.font.pixelSize.normal
                        text: Translation.tr("Arrow keys to navigate, Enter to select\nEsc or click anywhere to cancel")
                    }
                }

                GridLayout {
                    columns: 4
                    Layout.alignment: Qt.AlignHCenter
                    columnSpacing: 10
                    rowSpacing: 10

                    SessionActionButton {
                        id: sessionLock
                        size: Math.min(150, (sessionRoot.width - 70) / 4)
                        appear: sessionRoot.appearAt(0)
                        Component.onCompleted: forceActiveFocus()
                        buttonIcon: "lock"
                        buttonText: Translation.tr("Lock")
                        onClicked: {
                            Session.lock();
                            sessionRoot.hide();
                        }
                        KeyNavigation.right: sessionSleep
                        KeyNavigation.down: sessionHibernate
                    }
                    SessionActionButton {
                        id: sessionSleep
                        size: Math.min(150, (sessionRoot.width - 70) / 4)
                        appear: sessionRoot.appearAt(1)
                        buttonIcon: "dark_mode"
                        buttonText: Translation.tr("Sleep")
                        onClicked: {
                            Session.suspend();
                            sessionRoot.hide();
                        }
                        KeyNavigation.left: sessionLock
                        KeyNavigation.right: sessionLogout
                        KeyNavigation.down: sessionShutdown
                    }
                    SessionActionButton {
                        id: sessionLogout
                        size: Math.min(150, (sessionRoot.width - 70) / 4)
                        appear: sessionRoot.appearAt(2)
                        buttonIcon: "logout"
                        buttonText: Translation.tr("Logout")
                        onClicked: {
                            Session.logout();
                            sessionRoot.hide();
                        }
                        KeyNavigation.left: sessionSleep
                        KeyNavigation.right: sessionTaskManager
                        KeyNavigation.down: sessionReboot
                    }
                    SessionActionButton {
                        id: sessionTaskManager
                        size: Math.min(150, (sessionRoot.width - 70) / 4)
                        appear: sessionRoot.appearAt(3)
                        buttonIcon: "browse_activity"
                        buttonText: Translation.tr("Task Manager")
                        onClicked: {
                            Session.launchTaskManager();
                            sessionRoot.hide();
                        }
                        KeyNavigation.left: sessionLogout
                        KeyNavigation.down: sessionFirmwareReboot
                    }

                    SessionActionButton {
                        id: sessionHibernate
                        size: Math.min(150, (sessionRoot.width - 70) / 4)
                        appear: sessionRoot.appearAt(4)
                        buttonIcon: "downloading"
                        buttonText: Translation.tr("Hibernate")
                        onClicked: {
                            Session.hibernate();
                            sessionRoot.hide();
                        }
                        KeyNavigation.up: sessionLock
                        KeyNavigation.right: sessionShutdown
                    }
                    SessionActionButton {
                        id: sessionShutdown
                        size: Math.min(150, (sessionRoot.width - 70) / 4)
                        appear: sessionRoot.appearAt(5)
                        buttonIcon: "power_settings_new"
                        buttonText: Translation.tr("Shutdown")
                        onClicked: {
                            Session.poweroff();
                            sessionRoot.hide();
                        }
                        KeyNavigation.left: sessionHibernate
                        KeyNavigation.right: sessionReboot
                        KeyNavigation.up: sessionSleep
                    }
                    SessionActionButton {
                        id: sessionReboot
                        size: Math.min(150, (sessionRoot.width - 70) / 4)
                        appear: sessionRoot.appearAt(6)
                        buttonIcon: "restart_alt"
                        buttonText: Translation.tr("Reboot")
                        onClicked: {
                            Session.reboot();
                            sessionRoot.hide();
                        }
                        KeyNavigation.left: sessionShutdown
                        KeyNavigation.right: sessionFirmwareReboot
                        KeyNavigation.up: sessionLogout
                    }
                    SessionActionButton {
                        id: sessionFirmwareReboot
                        size: Math.min(150, (sessionRoot.width - 70) / 4)
                        appear: sessionRoot.appearAt(7)
                        buttonIcon: "settings_applications"
                        buttonText: Translation.tr("Reboot to firmware settings")
                        onClicked: {
                            Session.rebootToFirmware();
                            sessionRoot.hide();
                        }
                        KeyNavigation.up: sessionTaskManager
                        KeyNavigation.left: sessionReboot
                    }
                }

            }

            ColumnLayout {
                anchors {
                    top: contentColumn.bottom
                    topMargin: 10
                    horizontalCenter: contentColumn.horizontalCenter
                }
                spacing: 10

                Loader {
                    Layout.alignment: Qt.AlignHCenter
                    active: SessionWarnings.downloadRunning
                    visible: active
                    sourceComponent: DescriptionLabel {
                        text: Translation.tr("There might be a download in progress. Check your Downloads folder.")
                        textColor: Appearance.m3colors.m3onErrorContainer
                        color: Appearance.m3colors.m3errorContainer
                    }
                }

                Loader {
                    Layout.alignment: Qt.AlignHCenter
                    active: SessionWarnings.packageManagerRunning
                    visible: active
                    sourceComponent: DescriptionLabel {
                        text: Translation.tr("Your package manager is running")
                        textColor: Appearance.m3colors.m3onErrorContainer
                        color: Appearance.m3colors.m3errorContainer
                    }
                }
            }
        }
    }

    component DescriptionLabel: Rectangle {
        id: descriptionLabel
        property string text
        property color textColor: Appearance.colors.colOnTooltip
        color: Appearance.colors.colTooltip
        clip: true
        radius: Appearance.rounding.normal
        implicitHeight: descriptionLabelText.implicitHeight + 10 * 2
        implicitWidth: descriptionLabelText.implicitWidth + 15 * 2

        Behavior on implicitWidth {
            animation: Appearance.animation.elementMove.numberAnimation.createObject(this)
        }

        StyledText {
            id: descriptionLabelText
            anchors.centerIn: parent
            color: descriptionLabel.textColor
            text: descriptionLabel.text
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
