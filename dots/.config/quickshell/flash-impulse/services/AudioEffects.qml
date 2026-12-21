pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import "audioGraph.js" as Graph

// The module belongs to this client. Stopping it removes the filter without
// changing the preferred device, per-application routing or hardware volume.
Scope {
    id: root
    required property var options
    readonly property bool available: Pipewire.nodes.values.some(node => node?.name === "effect_input.flash_impulse")
    readonly property string controls: Graph.params(options)
    property int attempts: 0
    property string applied: ""

    onControlsChanged: if (available) apply.start()
    onAvailableChanged: {
        if (available) {
            watchdog.stop()
            apply.start()
        } else if (engine.running) {
            watchdog.restart()
        }
    }
    Component.onDestruction: {
        engine.running = false
        update.running = false
    }

    Timer {
        id: launch
        running: true
        interval: root.attempts ? 1200 : 100
        onTriggered: {
            if (engine.running) return
            root.attempts++
            root.applied = root.controls
            engine.command = ["pw-cli", "-m", "load-module", "libpipewire-module-filter-chain", Graph.graph(root.options)]
            engine.running = true
            watchdog.restart()
        }
    }
    Timer {
        id: watchdog
        interval: 2500
        onTriggered: {
            if (root.available && engine.running) return
            if (engine.running) engine.running = false
            else if (root.attempts < 3) launch.restart()
        }
    }
    Process {
        id: engine
        onExited: {
            watchdog.stop()
            if (root.attempts < 3) launch.restart()
        }
    }
    // Coalesce edits and apply the final value even when the previous
    // update is still running. The audio graph stays connected throughout.
    Timer {
        id: apply
        interval: 65
        onTriggered: {
            if (!engine.running || !root.available || root.controls === root.applied) return
            if (update.running) return
            update.pending = root.controls
            update.command = ["pw-cli", "set-param", "effect_input.flash_impulse", "Props", update.pending]
            update.running = true
        }
    }
    Process {
        id: update
        property string pending
        onExited: code => {
            if (code === 0) root.applied = pending
            if (pending !== root.controls) apply.start()
        }
    }
}
