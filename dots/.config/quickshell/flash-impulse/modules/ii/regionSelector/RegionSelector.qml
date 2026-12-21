pragma ComponentBehavior: Bound
import qs
import qs.modules.common
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

Scope {
    id: root

    property string recordingOutput: ""
    function dismiss() {
        GlobalStates.regionSelectorOpen = false
        recordingOutput = ""
    }

    property var action: RegionSelection.SnipAction.Copy
    property var selectionMode: RegionSelection.SelectionMode.RectCorners
    
    Variants {
        model: Quickshell.screens
        delegate: Loader {
            id: regionSelectorLoader
            required property var modelData
            active: GlobalStates.regionSelectorOpen && (!root.recordingOutput
                || modelData?.name === root.recordingOutput)

            sourceComponent: RegionSelection {
                screen: regionSelectorLoader.modelData
                onDismiss: root.dismiss()
                onRecordingSelected: output => root.recordingOutput = output
                action: root.action
                selectionMode: root.selectionMode
            }
        }
    }

    function screenshot() {
        if (recordingOutput) dismiss()
        root.action = RegionSelection.SnipAction.Copy
        root.selectionMode = RegionSelection.SelectionMode.RectCorners
        GlobalStates.regionSelectorOpen = true
    }

    function search() {
        if (recordingOutput) dismiss()
        root.action = RegionSelection.SnipAction.Search
        if (Config.options.search.imageSearch.useCircleSelection) {
            root.selectionMode = RegionSelection.SelectionMode.Circle
        } else {
            root.selectionMode = RegionSelection.SelectionMode.RectCorners
        }
        GlobalStates.regionSelectorOpen = true
    }

    function ocr() {
        if (recordingOutput) dismiss()
        root.action = RegionSelection.SnipAction.CharRecognition
        root.selectionMode = RegionSelection.SelectionMode.RectCorners
        GlobalStates.regionSelectorOpen = true
    }

    // Stop once, before taking screenshots or creating per-output windows.
    // An idle recorder returns 1. On an error, keep the desktop as it was.
    Process {
        id: stopRecorder
        command: [Directories.recordScriptPath, "--stop"]
        property int requestedAction
        onExited: (exitCode, exitStatus) => {
            if (exitCode === 1 && root.action === requestedAction)
                GlobalStates.regionSelectorOpen = true
        }
    }
    function requestRecording(action) {
        if (stopRecorder.running) return
        root.dismiss()
        root.action = action
        root.selectionMode = RegionSelection.SelectionMode.RectCorners
        stopRecorder.requestedAction = action
        stopRecorder.running = true
    }
    function record() {
        requestRecording(RegionSelection.SnipAction.Record)
    }

    function recordWithSound() {
        requestRecording(RegionSelection.SnipAction.RecordWithSound)
    }

    IpcHandler {
        target: "region"
        function recordingFinished() {
            if (root.recordingOutput) root.dismiss()
        }

        function screenshot() {
            root.screenshot()
        }
        function search() {
            root.search()
        }
        function ocr() {
            root.ocr()
        }
        function record() {
            root.record()
        }
        function recordWithSound() {
            root.recordWithSound()
        }
    }

    GlobalShortcut {
        name: "regionScreenshot"
        description: "Takes a screenshot of the selected region"
        onPressed: root.screenshot()
    }
    GlobalShortcut {
        name: "regionSearch"
        description: "Searches the selected region"
        onPressed: root.search()
    }
    GlobalShortcut {
        name: "regionOcr"
        description: "Recognizes text in the selected region"
        onPressed: root.ocr()
    }
    GlobalShortcut {
        name: "regionRecord"
        description: "Records the selected region"
        onPressed: root.record()
    }
    GlobalShortcut {
        name: "regionRecordWithSound"
        description: "Records the selected region with sound"
        onPressed: root.recordWithSound()
    }
}
