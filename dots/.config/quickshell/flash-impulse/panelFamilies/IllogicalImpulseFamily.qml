import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs
import qs.services

import qs.modules.common
import qs.modules.ii.background
import qs.modules.ii.bar
import qs.modules.ii.cheatsheet
import qs.modules.ii.displayConfirm
import qs.modules.ii.lock
import qs.modules.ii.mediaControls
import qs.modules.ii.notificationPopup
import qs.modules.ii.onScreenDisplay
import qs.modules.ii.overview
import qs.modules.ii.polkit
import qs.modules.ii.regionSelector
import qs.modules.ii.screenCorners
import qs.modules.ii.screenTranslator
import qs.modules.ii.sessionScreen
import qs.modules.ii.sidebarLeft
import qs.modules.ii.sidebarRight
import qs.modules.ii.themeTransition
import qs.modules.ii.overlay
import qs.modules.ii.verticalBar
import qs.modules.ii.wallpaperSelector

Scope {
    id: family
    function recover(section) {
        if (GlobalStates.screenLocked || DisplayManager.busy || PolkitService.active) return "busy";
        const panels = {bar: [bar, vertical], sidebars: [left, right], wallpaper: [background],
                        notifications: [notifications], overview: [overview]};
        const targets = panels[section];
        if (!targets) return "unknown";
        for (const panel of targets) panel.restart();
        return "ok";
    }
    Timer {
        id: exitTimer
        interval: 180
        onTriggered: {
            if (!GlobalStates.screenLocked && !DisplayManager.busy && !PolkitService.active)
                Qt.exit(42);
        }
    }
    IpcHandler {
        target: "desktop"
        function recover(section: string): string { return family.recover(section) }
        function polkit(): string { return PolkitService.agent.isRegistered ? "ready" : "fallback" }
        function status(): string {
            return GameMode.profile + " · Polkit " + (PolkitService.agent.isRegistered ? "✓" : "fallback")
        }
        function restart(): string {
            if (GlobalStates.screenLocked || DisplayManager.busy || PolkitService.active) return "busy";
            exitTimer.restart();
            return "ok";
        }
    }

    // The loader destroys the old bar asynchronously. Keep shortcuts
    // registered exactly once while the user switches orientation.
    IpcHandler {
        target: "bar"

        function toggle(): void {
            GlobalStates.barOpen = !GlobalStates.barOpen
        }

        function close(): void {
            GlobalStates.barOpen = false
        }

        function open(): void {
            GlobalStates.barOpen = true
        }
    }

    GlobalShortcut {
        name: "barToggle"
        description: "Toggles bar on press"

        onPressed: {
            GlobalStates.barOpen = !GlobalStates.barOpen;
        }
    }

    GlobalShortcut {
        name: "barOpen"
        description: "Opens bar on press"

        onPressed: {
            GlobalStates.barOpen = true;
        }
    }

    GlobalShortcut {
        name: "barClose"
        description: "Closes bar on press"

        onPressed: {
            GlobalStates.barOpen = false;
        }
    }

    PanelLoader { extraCondition: !Config.options.bar.vertical; id: bar; component: Bar {} }
    PanelLoader { id: background; component: Background {} }
    PanelLoader { component: Cheatsheet {} }
    PanelLoader { component: DisplayConfirm {} }
    PanelLoader { component: Lock {} }
    PanelLoader { component: MediaControls {} }
    PanelLoader { id: notifications; component: NotificationPopup {} }
    PanelLoader { component: OnScreenDisplay {} }
    PanelLoader { component: Overlay {} }
    PanelLoader { id: overview; component: Overview {} }
    PanelLoader { component: Polkit {} }
    PanelLoader { component: RegionSelector {} }
    PanelLoader { component: ScreenCorners {} }
    PanelLoader { component: ScreenTranslator {} }
    PanelLoader { component: SessionScreen {} }
    PanelLoader { id: left; component: SidebarLeft {} }
    PanelLoader { id: right; component: SidebarRight {} }
    PanelLoader { component: ThemeTransitionOverlay {} }
    PanelLoader { extraCondition: Config.options.bar.vertical; id: vertical; component: VerticalBar {} }
    PanelLoader { component: WallpaperSelector {} }
}
