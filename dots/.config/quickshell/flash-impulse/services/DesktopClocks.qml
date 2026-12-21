pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs
import qs.modules.common
import "clockVisibility.js" as Visibility

Singleton {
    id: root
    property var screens: ({})
    function report(name, box) {
        if (!name || (!box && !screens[name])) return
        const next = Object.assign({}, screens)
        if (box) next[name] = box
        else delete next[name]
        screens = next
    }
    readonly property bool tracking: Config.options.bar.hideDuplicateClock && Config.options.bar.modules.clock
        && !Config.options.bar.vertical && !GlobalStates.screenLocked && Object.keys(screens).length > 0
    readonly property bool floating: tracking && HyprlandData.windowList.some(w =>
        (w.floating || w.pinned) && Visibility.onScreen(w, HyprlandData.monitors))
    readonly property var clients: {
        if (!floating) return HyprlandData.windowList
        const live = {}
        for (const top of Hyprland.toplevels.values) {
            const data = top.lastIpcObject
            if (data?.at && data?.size) live[data.address] = data
        }
        return HyprlandData.windowList.map(w => (w.floating || w.pinned) ? (live[w.address] ?? w) : w)
    }
    function duplicate(name) {
        const rect = screens[name]
        if (!tracking || !rect || GlobalStates.overlayOpen || GlobalStates.overviewOpen) return 0
        return Visibility.unobstructed(rect, name, HyprlandData.monitors, clients, HyprlandData.layers)
            ? (rect.date ? 3 : 1) : 0
    }

    // Moving floating clients does not always produce a socket event.
    Timer {
        interval: 280
        repeat: true
        running: root.floating
        onTriggered: Hyprland.refreshToplevels()
    }
    Connections {
        target: Hyprland
        enabled: root.tracking
        function onRawEvent(event) {
            if ((event.name === "openlayer" || event.name === "closelayer") && event.data !== "quickshell:popup")
                layerDelay.restart()
        }
    }
    Timer { id: layerDelay; interval: 95; onTriggered: HyprlandData.updateLayers() }
}
