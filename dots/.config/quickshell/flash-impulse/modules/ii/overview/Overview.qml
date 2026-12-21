import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: overviewScope
    property bool dontAutoCancelSearch: false

    readonly property bool blocked: GlobalStates.screenLocked || GlobalStates.sessionOpen
        || GlobalStates.regionSelectorOpen || GlobalStates.wallpaperSelectorOpen
        || GlobalStates.desktopEditor !== "" || GlobalStates.overlayOpen
    readonly property bool interrupted: blocked || GlobalStates.overviewOpen
        || GlobalStates.sidebarLeftOpen || GlobalStates.sidebarRightOpen
    onInterruptedChanged: if (interrupted) GlobalStates.searchOpen = false

    function openLauncher() {
        if (blocked || GlobalStates.searchOpen) return
        if (!Config.options.launcher.appDrawer) {
            GlobalStates.overviewOpen = true
            return
        }
        GlobalFocusGrab.dismiss()
        GlobalStates.sidebarLeftOpen = false
        GlobalStates.sidebarRightOpen = false
        drawer.output = Hyprland.focusedMonitor?.name ?? Quickshell.screens[0]?.name ?? ""
        GlobalStates.searchOpen = true
    }

    function toggleLauncher() {
        if (GlobalStates.overviewOpen || GlobalStates.searchOpen) GlobalStates.closeLauncher()
        else openLauncher()
    }

    function toggleWorkspaces() {
        if (blocked) return
        GlobalStates.searchOpen = false
        GlobalStates.overviewOpen = !GlobalStates.overviewOpen
    }

    function openTools(query) {
        if (blocked) return
        GlobalStates.searchOpen = false
        dontAutoCancelSearch = true
        panelWindow.setSearchingText(query)
        GlobalStates.overviewOpen = true
        searchWidget.focusSearchInput()
    }

    // Release input immediately. Only keep the visual tree alive for the exit.
    Loader {
        id: drawer
        property string output: ""
        property bool presented: false
        property real reveal: 0
        onActiveChanged: if (!active) presented = false
        // The first icon lookup can take longer than the entire opening
        // animation. Input is live immediately, motion starts on presentation.
        function move(open) {
            fade.stop()
            const destination = open ? 1 : 0
            const distance = Math.abs(reveal - destination)
            if (!Impulse.motion || !distance || overviewScope.interrupted) {
                reveal = destination
                return
            }
            if (open && !presented) return
            fade.to = destination
            fade.duration = Math.round(Impulse.ms(open ? 280 : 165) * distance)
            fade.start()
        }
        NumberAnimation { id: fade; target: drawer; property: "reveal" }
        Connections {
            target: GlobalStates
            function onSearchOpenChanged() { drawer.move(GlobalStates.searchOpen) }
        }
        active: GlobalStates.searchOpen || (reveal > 0 && !overviewScope.interrupted)
        sourceComponent: PanelWindow {
            screen: Quickshell.screens.find(s => s.name === drawer.output) ?? Quickshell.screens[0]
            visible: drawer.active
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "quickshell:overlay"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: GlobalStates.searchOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            color: "transparent"
            anchors { top: true; bottom: true; left: true; right: true }
            mask: Region { item: GlobalStates.searchOpen ? content : null }
            Connections {
                target: content.Window.window
                enabled: GlobalStates.searchOpen && !drawer.presented
                function onFrameSwapped() {
                    if (!GlobalStates.searchOpen || drawer.presented) return
                    drawer.presented = true
                    drawer.move(true)
                }
            }
            AppDrawer {
                id: content
                anchors.fill: parent
                reveal: drawer.reveal
            }
        }
    }

    PanelWindow {
        id: panelWindow
        readonly property string searchingText: searchWidget.searchingText
        readonly property HyprlandMonitor monitor: Hyprland.monitorFor(panelWindow.screen)
        property bool monitorIsFocused: (Hyprland.focusedMonitor?.id == monitor?.id)
        visible: GlobalStates.overviewOpen

        WlrLayershell.namespace: "quickshell:overview"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: GlobalStates.overviewOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        color: "transparent"

        mask: Region {
            item: GlobalStates.overviewOpen ? columnLayout : null
        }

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        Connections {
            target: GlobalStates
            function onOverviewOpenChanged() {
                if (!GlobalStates.overviewOpen) {
                    searchWidget.disableExpandAnimation();
                    overviewScope.dontAutoCancelSearch = false;
                    GlobalFocusGrab.dismiss();
                } else {
                    if (!overviewScope.dontAutoCancelSearch) {
                        searchWidget.cancelSearch();
                    }
                    GlobalFocusGrab.addDismissable(panelWindow);
                }
            }
        }

        Connections {
            target: GlobalFocusGrab
            function onDismissed() {
                GlobalStates.overviewOpen = false;
            }
        }
        implicitWidth: columnLayout.implicitWidth
        implicitHeight: columnLayout.implicitHeight

        function setSearchingText(text) {
            searchWidget.setSearchingText(text);
            searchWidget.focusFirstItem();
        }

        Column {
            id: columnLayout
            visible: GlobalStates.overviewOpen
            anchors {
                horizontalCenter: parent.horizontalCenter
                top: parent.top
            }
            spacing: -8

            Keys.onPressed: event => {
                if (event.key === Qt.Key_Escape) {
                    GlobalStates.overviewOpen = false;
                }
            }

            SearchWidget {
                id: searchWidget
                anchors.horizontalCenter: parent.horizontalCenter
            }

            Loader {
                id: overviewLoader
                anchors.horizontalCenter: parent.horizontalCenter
                active: GlobalStates.overviewOpen && (Config?.options.overview.enable ?? true)
                sourceComponent: OverviewWidget {
                    screen: panelWindow.screen
                    visible: (panelWindow.searchingText == "")
                }
            }
        }
    }

    function toggleClipboard() {
        if (GlobalStates.overviewOpen && overviewScope.dontAutoCancelSearch) {
            GlobalStates.overviewOpen = false;
            return;
        }
        openTools(Config.options.search.prefix.clipboard)
    }

    function toggleEmojis() {
        if (GlobalStates.overviewOpen && overviewScope.dontAutoCancelSearch) {
            GlobalStates.overviewOpen = false;
            return;
        }
        openTools(Config.options.search.prefix.emojis)
    }

    IpcHandler {
        target: "search"

        function toggle() { overviewScope.toggleLauncher() }
        function status(): string {
            return GlobalStates.searchOpen ? "drawer" : GlobalStates.overviewOpen ? "overview" : "closed"
        }
        function workspacesToggle() { overviewScope.toggleWorkspaces() }
        function close() { GlobalStates.closeLauncher() }
        function open() { overviewScope.openLauncher() }
        function toggleReleaseInterrupt() {
            GlobalStates.superReleaseMightTrigger = false;
        }
        function clipboardToggle() {
            overviewScope.toggleClipboard();
        }
    }

    GlobalShortcut {
        name: "searchToggle"
        description: "Toggle the app launcher"
        onPressed: overviewScope.toggleLauncher()
    }
    GlobalShortcut {
        name: "overviewWorkspacesClose"
        description: "Close the launcher or overview"
        onPressed: GlobalStates.closeLauncher()
    }
    GlobalShortcut {
        name: "overviewWorkspacesToggle"
        description: "Toggles overview on press"

        onPressed: overviewScope.toggleWorkspaces()
    }
    GlobalShortcut {
        name: "searchToggleRelease"
        description: "Toggle the app launcher on release"

        onPressed: {
            GlobalStates.superReleaseMightTrigger = true;
        }

        onReleased: {
            if (!GlobalStates.superReleaseMightTrigger) {
                GlobalStates.superReleaseMightTrigger = true;
                return;
            }
            overviewScope.toggleLauncher()
        }
    }
    GlobalShortcut {
        name: "searchToggleReleaseInterrupt"
        description: "Interrupts possibility of search being toggled on release. " + "This is necessary because GlobalShortcut.onReleased in quickshell triggers whether or not you press something else while holding the key. " + "To make sure this works consistently, use binditn = MODKEYS, catchall in an automatically triggered submap that includes everything."

        onPressed: {
            GlobalStates.superReleaseMightTrigger = false;
        }
    }
    GlobalShortcut {
        name: "overviewClipboardToggle"
        description: "Toggle clipboard query on overview widget"

        onPressed: {
            overviewScope.toggleClipboard();
        }
    }

    GlobalShortcut {
        name: "overviewEmojiToggle"
        description: "Toggle emoji query on overview widget"

        onPressed: {
            overviewScope.toggleEmojis();
        }
    }
}
