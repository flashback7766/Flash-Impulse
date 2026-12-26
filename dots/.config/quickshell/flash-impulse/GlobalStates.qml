import qs.modules.common
import qs.services
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
pragma Singleton
pragma ComponentBehavior: Bound

Singleton {
    id: root
    property bool barOpen: true
    property bool crosshairOpen: false
    property bool sidebarLeftOpen: false
    property bool sidebarRightOpen: false
    property bool layoutPickerOpen: false
    property bool mediaControlsOpen: false
    property bool osdBrightnessOpen: false
    property bool osdVolumeOpen: false
    property bool overlayOpen: false
    property string desktopEditor: ""
    IpcHandler {
        target: "desktopWidgets"
        function edit(): void {
            if (!root.screenLocked)
                root.desktopEditor = Hyprland.focusedMonitor?.name ?? Quickshell.screens[0]?.name ?? ""
        }
        function cancel(): void { root.desktopEditor = "" }
        function status(): string { return root.desktopEditor || "closed" }
        function layout(): string {
            return DesktopLayouts.synced ? "shared" : "independent"
        }
        function sync(output: string): string {
            if (root.screenLocked || root.desktopEditor || !Persistent.ready) return "busy"
            if (DesktopLayouts.synced) return "shared"
            return DesktopLayouts.synchronize(output) ? "shared" : "unavailable"
        }
        function separate(): string {
            if (root.screenLocked || root.desktopEditor || !Persistent.ready) return "busy"
            DesktopLayouts.separate()
            return "independent"
        }
    }
    property bool overviewOpen: false
    property bool regionSelectorOpen: false
    property bool searchOpen: false
    function closeLauncher() {
        searchOpen = false
        overviewOpen = false
    }
    // Held across reloads. As a plain property it reset to false whenever the
    // config reloaded, which released the session lock — so editing any QML file
    // while the screen was locked unlocked the machine.
    property alias screenLocked: lockState.screenLocked
    property alias ambientDisplay: lockState.ambientDisplay
    signal ambientLockRequested()
    // Keep the last desktop frame intact until the compositor has covered
    // every output. Preload after authentication, still behind that cover.
    // Collect geometry and public indicators. The secure surface never reads
    // a desktop texture, window title, terminal buffer or clipboard.
    signal collectLockLayout(var parts, var tilts)
    property bool desktopSuspended: false
    property real desktopReveal: 1
    // One continuous camera across the desktop, lock and release surfaces.
    property var wallpaperCamera: null
    // The animation can finish while the shell is unloading singletons.
    // Keep the bar's short smoothstep independent of their teardown order.
    readonly property real barReveal: {
        const t = Math.min(1, desktopReveal / 0.78)
        return t * t * (3 - 2 * t)
    }
    onDesktopSuspendedChanged: {
        if (desktopSuspended) {
            restoreDesktop.stop()
            desktopReveal = 0
        }
    }
    NumberAnimation {
        id: restoreDesktop
        target: root
        property: "desktopReveal"
        to: 1
        duration: WallpaperSource.lockMs(490)
        easing.type: Easing.Linear
    }
    onScreenLockedChanged: {
        if (screenLocked) {
            closeLauncher()
        } else {
            ambientDisplay = false
            // Start the reveal after teardown has drained the last
            // locked frame. A relock in the same turn cancels it.
            if (desktopReveal < 1 && WallpaperSource.animateLock) {
                Qt.callLater(() => {
                    if (!root.screenLocked && root.desktopReveal < 1) restoreDesktop.restart()
                })
            } else desktopReveal = 1
        }
    }
    property bool screenLockContainsCharacters: false
    property bool screenUnlockFailed: false
    property bool screenTranslatorOpen: false
    property bool sessionOpen: false
    // Where on the focused screen the session menu should appear to come from,
    // in that screen's pixels. Set by whatever opened it when there is a real
    // thing on screen it should grow out of — the power button in the right
    // sidebar — and left negative for a keybind or an IPC call, which have no
    // position and get the centre instead.
    property real sessionOriginX: -1
    property real sessionOriginY: -1

    function openSessionFrom(x: real, y: real): void {
        root.sessionOriginX = x;
        root.sessionOriginY = y;
        root.sessionOpen = true;
    }
    property bool superDown: false
    property bool superReleaseMightTrigger: true
    property bool wallpaperSelectorOpen: false
    property bool workspaceShowNumbers: false
    Timer {
        interval: Config.options.bar.workspaces.showNumberDelay
        running: root.superDown && !root.screenLocked
        onTriggered: root.workspaceShowNumbers = true
    }
    onSuperDownChanged: if (!superDown) workspaceShowNumbers = false

    // Mirrors of the Ai service's busy state, written by Ai itself. The bar
    // button and the sidebar wrapper used to bind straight to Ai.*, which
    // constructed the singleton — ollama probe, MCP subprocesses, chat-store
    // index and all — at every shell startup before anyone opened the chat.
    // Defaults are Ai's own initial values, so the two agree before Ai exists.
    property bool aiGenerating: false
    property bool aiConversationIdle: true
    property int aiQueuedMessages: 0
    property int aiPendingFilePathLength: 0

    PersistentProperties {
        id: lockState
        reloadableId: "globalLockState"
        property bool screenLocked: false
        property bool ambientDisplay: false
    }

    onSidebarRightOpenChanged: {
        if (GlobalStates.sidebarRightOpen) {
            Notifications.timeoutAll();
            Notifications.markAllRead();
        } else {
            root.layoutPickerOpen = false;
        }
    }

    GlobalShortcut {
        name: "workspaceNumber"
        description: "Hold to show workspace numbers, release to show icons"

        onPressed: {
            root.superDown = true
        }
        onReleased: {
            root.superDown = false
        }
    }
}
