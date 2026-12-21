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
    // An automatically placed classic clock may not have persisted x/y.
    // Keep its last desktop anchor while the underlying wallpaper is hidden.
    property var classicPositions: ({})
    function classic(name, box) {
        if (!name || (!box && !classicPositions[name])) return
        const next = Object.assign({}, classicPositions)
        if (box) next[name] = box
        else delete next[name]
        classicPositions = next
    }

    property var screens: ({})
    function report(name, box) {
        if (!name || (!box && !screens[name])) return
        const next = Object.assign({}, screens)
        if (box) next[name] = box
        else delete next[name]
        screens = next
    }
    readonly property bool tracking: Config.options.bar.hideDuplicateClock && Config.options.bar.modules.clock
        && !Config.options.bar.vertical && !GlobalStates.desktopSuspended && Object.keys(screens).length > 0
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
    function windowShapes() {
        return Visibility.windowShapes(HyprlandData.monitors, clients)
    }
    function uncovered(name, box) {
        return !GlobalStates.overlayOpen && !GlobalStates.overviewOpen && !GlobalStates.searchOpen
            && Visibility.unobstructed(box, name, HyprlandData.monitors, clients, HyprlandData.layers)
    }
    function duplicate(name) {
        const rect = screens[name]
        return tracking && rect && uncovered(name, rect) ? (rect.date ? 3 : 1) : 0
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
