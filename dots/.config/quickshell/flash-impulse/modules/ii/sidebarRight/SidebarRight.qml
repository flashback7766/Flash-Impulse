import qs
import qs.services
import qs.modules.common
import QtQuick
import Quickshell.Io
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: root
    readonly property bool compact: Config.options.sidebar.layout === "compact"
    readonly property bool fromBottom: Config.options.bar.bottom && !Config.options.bar.vertical
    readonly property bool modern: compact || Config.options.sidebar.layout === "full"
    readonly property int edge: modern ? (compact ? 16 : 12) : Appearance.sizes.hyprlandGapsOut
    readonly property int gap: modern ? 12 : Appearance.sizes.hyprlandGapsOut
    readonly property int sidebarWidth: modern ? (compact ? 456 : 426) + edge + Appearance.sizes.elevationMargin : Appearance.sizes.sidebarWidth

    PanelWindow {
        id: panelWindow
        property real progress: GlobalStates.sidebarRightOpen ? 1 : 0
        Behavior on progress {
            enabled: root.modern && Impulse.motion
            NumberAnimation {
                duration: Impulse.ms(GlobalStates.sidebarRightOpen ? 395 : 155)
                easing.type: GlobalStates.sidebarRightOpen ? Easing.OutQuad : Easing.InQuad
            }
        }
        visible: !GlobalStates.screenLocked && (GlobalStates.sidebarRightOpen || (root.modern && progress > 0))
        readonly property bool interactive: visible && GlobalStates.sidebarRightOpen
        // Drop the input region immediately, even while the last frames are painted.
        mask: Region { width: panelWindow.interactive ? panelWindow.width : 0; height: panelWindow.height }

        function hide() {
            GlobalStates.sidebarRightOpen = false;
        }

        exclusiveZone: 0
        implicitWidth: Math.min(root.sidebarWidth, screen.width)
        // A compact panel must not intercept clicks below its visible edge.
        implicitHeight: Math.min(screen.height - Appearance.sizes.barHeight,
            (sidebarContentLoader.item?.preferredHeight ?? 720) + 2 * root.gap)
        WlrLayershell.namespace: "quickshell:sidebarRight"
        WlrLayershell.keyboardFocus: GlobalStates.sidebarRightOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        color: "transparent"

        anchors {
            top: !root.compact || !root.fromBottom
            right: true
            bottom: !root.compact || root.fromBottom
        }

        onInteractiveChanged: {
            if (interactive) {
                GlobalFocusGrab.addDismissable(panelWindow);
            } else {
                GlobalFocusGrab.removeDismissable(panelWindow);
            }
        }
        Connections {
            target: GlobalFocusGrab
            function onDismissed() {
                panelWindow.hide();
            }
        }

        DeferredLoader {
            id: sidebarContentLoader
            wanted: panelWindow.visible
            enabled: panelWindow.interactive
            opacity: root.modern ? Math.min(1, panelWindow.progress * 1.6) : 1
            transformOrigin: root.fromBottom ? Item.BottomRight : Item.TopRight
            scale: root.compact ? 0.945 + 0.055 * panelWindow.progress : 1
            transform: Translate {
                x: root.modern ? (1 - panelWindow.progress) * (root.compact ? 12 : 36) : 0
                y: root.compact ? (1 - panelWindow.progress) * (root.fromBottom ? 12 : -12) : 0
            }
            unloadDelay: (Config?.options.sidebar.unloadDelaySeconds ?? 300) * 1000
            anchors {
                fill: parent
                margins: root.gap
                rightMargin: root.edge
                leftMargin: Appearance.sizes.elevationMargin
            }

            focus: GlobalStates.sidebarRightOpen
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Escape) {
                    if (GlobalStates.layoutPickerOpen) GlobalStates.layoutPickerOpen = false;
                    else panelWindow.hide();
                }
            }

            sourceComponent: SidebarRightContent {
                sidebarWidth: panelWindow.width
                entrance: panelWindow.progress
            }
        }
    }

    IpcHandler {
        target: "sidebarRight"

        function toggle(): void {
            GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen;
        }

        function close(): void {
            GlobalStates.sidebarRightOpen = false;
        }

        function open(): void {
            GlobalStates.sidebarRightOpen = true;
        }
    }

    GlobalShortcut {
        name: "sidebarRightToggle"
        description: "Toggles right sidebar on press"

        onPressed: {
            GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen;
        }
    }
    GlobalShortcut {
        name: "sidebarRightOpen"
        description: "Opens right sidebar on press"

        onPressed: {
            GlobalStates.sidebarRightOpen = true;
        }
    }
    GlobalShortcut {
        name: "sidebarRightClose"
        description: "Closes right sidebar on press"

        onPressed: {
            GlobalStates.sidebarRightOpen = false;
        }
    }
}
