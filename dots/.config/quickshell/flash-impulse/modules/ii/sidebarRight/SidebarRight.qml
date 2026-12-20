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
        // Let Qt create glyphs and upload the initial textures before starting
        // the clock. If a close is reversed on screen, keep the current frame.
        property bool presented: false
        onVisibleChanged: if (!visible) presented = false
        Connections {
            target: sidebarContentLoader.Window.window
            enabled: panelWindow.visible && !panelWindow.presented
            function onFrameSwapped() {
                if (panelWindow.visible && sidebarContentLoader.status === Loader.Ready)
                    panelWindow.presented = true
            }
        }
        property real progress: GlobalStates.sidebarRightOpen && (presented || !Impulse.motion) ? 1 : 0
        Behavior on progress {
            enabled: Impulse.motion
            // Constant timeline speed keeps a half-finished reverse short.
            SmoothedAnimation {
                velocity: 1000 / Math.max(1, Impulse.ms(GlobalStates.sidebarRightOpen ? 375 : 185))
                maximumEasingTime: 18
                reversingMode: SmoothedAnimation.Immediate
            }
        }
        readonly property real surface: Impulse.phase(progress, 0, root.modern ? 0.63 : 1)
        visible: !GlobalStates.screenLocked && (GlobalStates.sidebarRightOpen || progress > 0)
        readonly property bool interactive: visible && GlobalStates.sidebarRightOpen
        // Keep one Wayland surface. Only the visible content receives input,
        // including during a drawer transition and on bottom-bar setups.
        mask: Region {
            x: sidebarContentLoader.x
            y: sidebarContentLoader.y
            width: panelWindow.interactive ? sidebarContentLoader.width : 0
            height: sidebarContentLoader.height
        }

        function hide() {
            GlobalStates.sidebarRightOpen = false;
        }

        exclusiveZone: 0
        implicitWidth: Math.min(root.sidebarWidth, screen.width)
        WlrLayershell.namespace: "quickshell:sidebarRight"
        WlrLayershell.keyboardFocus: GlobalStates.sidebarRightOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        color: "transparent"

        anchors {
            top: true
            right: true
            bottom: true
        }

        readonly property bool grabReady: interactive && presented
        onGrabReadyChanged: {
            if (grabReady) {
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
            // Composite the drawer before fading. Per-child opacity otherwise
            // exposes multiple overlapping backgrounds during the first frames.
            layer.enabled: panelWindow.visible && panelWindow.surface < 1 && Impulse.motion
            opacity: panelWindow.surface
            // Only translate the surface. Keep native text at its final scale.
            x: Appearance.sizes.elevationMargin + Math.round((1 - panelWindow.surface) * 22)
            y: root.compact && root.fromBottom ? parent.height - height - root.gap : root.gap
            width: parent.width - root.edge - Appearance.sizes.elevationMargin
            height: Math.max(0, Math.min(parent.height - 2 * root.gap,
                root.compact ? Math.ceil(item?.preferredHeight ?? 720) : parent.height))
            unloadDelay: (Config?.options.sidebar.unloadDelaySeconds ?? 300) * 1000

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
