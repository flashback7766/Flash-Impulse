pragma Singleton
pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets

Singleton {
    id: root

    signal requestCenter(string identifier)

    readonly property list<var> availableWidgets: [
        { identifier: "crosshair", title: Translation.tr("Crosshair"), materialSymbol: "point_scan" },
        { identifier: "fpsLimiter", title: Translation.tr("MangoHud FPS"), materialSymbol: "animation" },
        { identifier: "floatingImage", title: Translation.tr("Floating image"), materialSymbol: "imagesmode" },
        { identifier: "recorder", title: Translation.tr("Screen recorder"), materialSymbol: "screen_record" },
        { identifier: "resources", title: Translation.tr("System resources"), materialSymbol: "browse_activity" },
        { identifier: "notes", title: Translation.tr("Notes"), materialSymbol: "note_stack" },
        { identifier: "volumeMixer", title: Translation.tr("Volume mixer"), materialSymbol: "volume_up" },
    ]

    readonly property var openWidgets: availableWidgets.filter(w => Persistent.states.overlay.open.includes(w.identifier))
    readonly property bool hasPinnedWidgets: openWidgets.some(w => Persistent.states.overlay[w.identifier]?.pinned)
    property real reveal: GlobalStates.overlayOpen ? 1 : 0
    Behavior on reveal { ImpulseMove { time: GlobalStates.overlayOpen ? 235 : 155 } }

    // The recorder delegate may disappear during the fade. Keep its request
    // here and give the compositor a frame to remove the panel before capture.
    property var captureCommand: null
    function capture(command) {
        if (captureCommand || GlobalStates.screenLocked) return;
        captureCommand = command;
        GlobalStates.overlayOpen = false;
    }
    Timer {
        running: !!root.captureCommand && root.reveal === 0
        interval: 65
        onTriggered: {
            if (!GlobalStates.screenLocked && !GlobalStates.overlayOpen)
                Quickshell.execDetached(root.captureCommand);
            root.captureCommand = null;
        }
    }
    Connections {
        target: GlobalStates
        function onOverlayOpenChanged() {
            if (GlobalStates.overlayOpen) root.captureCommand = null;
        }
        function onScreenLockedChanged() {
            if (GlobalStates.screenLocked) root.captureCommand = null;
        }
    }

    property list<Region> clickableRegions: []
    function registerRegion(region, active) {
        if (active && !clickableRegions.includes(region))
            clickableRegions.push(region);
        else if (!active && clickableRegions.includes(region))
            clickableRegions = clickableRegions.filter(r => r !== region);
    }
}
