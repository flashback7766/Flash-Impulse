pragma ComponentBehavior: Bound
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: root
    readonly property var focusedScreen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    property string currentIndicator: "volume"
    property string protectionMessage: ""
    readonly property bool shown: GlobalStates.osdVolumeOpen || GlobalStates.osdBrightnessOpen
    property real reveal: 0
    // The layer and its indicator have to be mapped before the visual
    // timer starts. Continue from the same value on fast repeat presses.
    function move(open) {
        motion.stop()
        const destination = open ? 1 : 0
        if (!Impulse.motion || reveal === destination) {
            reveal = destination
            return
        }
        if (open && !osdLoader.item?.presented) return
        motion.to = destination
        motion.time = Math.round((open ? 190 : 145) * Math.abs(reveal - destination))
        motion.start()
    }
    ImpulseMove { id: motion; target: root; property: "reveal" }

    function hide() {
        GlobalStates.osdVolumeOpen = false
        GlobalStates.osdBrightnessOpen = false
    }
    function triggerOsd(kind = "volume", warning = "") {
        currentIndicator = kind
        protectionMessage = warning
        // Open the new channel before releasing the old one so that a
        // volume/brightness switch never unmaps the layer.
        if (kind === "volume") {
            GlobalStates.osdVolumeOpen = true
            GlobalStates.osdBrightnessOpen = false
        } else {
            GlobalStates.osdBrightnessOpen = true
            GlobalStates.osdVolumeOpen = false
        }
        osdTimeout.restart()
    }
    onShownChanged: {
        if (!shown) osdTimeout.stop()
        move(shown)
    }
    onRevealChanged: if (!shown && reveal === 0) protectionMessage = ""

    Timer {
        id: osdTimeout
        interval: Math.max(root.protectionMessage ? 1800 : 100, Config.options.osd.timeout)
        onTriggered: root.hide()
    }

    Connections {
        target: Brightness
        function onBrightnessChanged() { root.triggerOsd("brightness") }
    }
    Connections {
        target: Hyprsunset
        function onGammaChangeAttempt() { root.triggerOsd("gamma") }
    }
    // Protection clamps the volume and can emit a second change in the
    // same event loop. Give the warning priority over that feedback.
    property string pendingWarning: ""
    function flushVolume() {
        root.triggerOsd("volume", pendingWarning)
        pendingWarning = ""
    }
    Connections {
        target: Audio.sink?.audio ?? null
        function onVolumeChanged() { if (Audio.ready) Qt.callLater(root.flushVolume) }
        function onMutedChanged() { if (Audio.ready) Qt.callLater(root.flushVolume) }
    }
    Connections {
        target: Audio
        function onSinkProtectionTriggered(reason) {
            root.pendingWarning = reason
            Qt.callLater(root.flushVolume)
        }
    }

    Loader {
        id: osdLoader
        active: !!root.focusedScreen && (root.shown || root.reveal > 0)
        sourceComponent: PanelWindow {
            id: panel
            property bool presented: false
            Connections {
                target: body.Window.window
                enabled: !panel.presented && root.shown
                function onFrameSwapped() {
                    if (panel.presented || !root.shown) return
                    panel.presented = true
                    root.move(true)
                }
            }
            screen: root.focusedScreen
            color: "transparent"
            WlrLayershell.namespace: "quickshell:onScreenDisplay"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            mask: Region {}
            readonly property bool above: !Config.options.bar.bottom || Config.options.bar.vertical
            readonly property int inset: (Config.options.bar.vertical ? 0 : Appearance.sizes.barHeight) + 10
            anchors { top: above; bottom: !above }
            margins { top: inset; bottom: inset }
            implicitWidth: Math.min(Appearance.sizes.osdWidth + 28, Math.max(1, (screen?.width ?? 320) - 24))
            implicitHeight: body.implicitHeight + 12

            Column {
                id: body
                width: parent.width
                y: 6 + (panel.above ? -6 : 6) * (1 - root.reveal)
                opacity: root.reveal
                spacing: Impulse.iconGap
                Loader {
                    width: parent.width
                    source: root.currentIndicator === "brightness" ? "indicators/BrightnessIndicator.qml"
                        : root.currentIndicator === "gamma" ? "indicators/GammaIndicator.qml" : "indicators/VolumeIndicator.qml"
                }
                Rectangle {
                    visible: !!root.protectionMessage
                    width: parent.width
                    implicitHeight: warning.implicitHeight + 18
                    radius: Impulse.controlRadius
                    color: Impulse.warmTint
                    ImpulseText {
                        id: warning
                        anchors.centerIn: parent
                        width: parent.width - 24
                        wrapMode: Text.Wrap
                        font.pixelSize: 13
                        color: Impulse.accent
                        text: root.protectionMessage
                    }
                }
            }
        }
    }
    IpcHandler {
        target: "osdVolume"
        function trigger(): void { root.triggerOsd() }
        function hide(): void { root.hide() }
        function toggle(): void { if (root.shown) root.hide(); else root.triggerOsd() }
    }
    GlobalShortcut {
        name: "osdVolumeTrigger"
        description: "Triggers volume OSD on press"
        onPressed: root.triggerOsd()
    }
    GlobalShortcut {
        name: "osdVolumeHide"
        description: "Hides volume OSD on press"
        onPressed: root.hide()
    }
}
