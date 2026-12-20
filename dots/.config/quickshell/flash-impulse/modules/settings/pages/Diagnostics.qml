pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.modules.common
import qs.modules.common.widgets

ContentPage {
    id: page
    forceWidth: true
    property var report: ({})
    property var display: ({})
    property string feedback: ""
    readonly property string tool: Quickshell.shellPath("scripts/desktop/desktop.py")

    function refresh() {
        if (!probe.running) probe.running = true;
        if (!screens.running) screens.running = true;
    }
    function action(target, method, value) {
        if (operation.running) return;
        feedback = "";
        operation.exec(["qs", "-c", "flash-impulse", "ipc", "call", target, method, value]);
    }
    Component.onCompleted: refresh()

    Process {
        id: probe
        command: ["python3", page.tool, "diagnose"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { page.report = JSON.parse(text); }
                catch (e) { page.report = {error: Translation.tr("Check failed")}; }
            }
        }
    }
    Process {
        id: screens
        command: ["python3", page.tool, "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { page.display = JSON.parse(text); }
                catch (e) { page.display = {error: Translation.tr("Check failed")}; }
            }
        }
    }
    Process {
        id: operation
        stdout: StdioCollector {
            onStreamFinished: {
                page.feedback = text.trim() === "ok" ? Translation.tr("Request accepted") :
                    (text.trim() || Translation.tr("Check failed"));
                updateLater.restart();
            }
        }
    }
    Timer { id: updateLater; interval: 950; onTriggered: page.refresh() }

    component Reading: ColumnLayout {
        id: row
        required property string label
        required property string value
        Layout.fillWidth: true
        spacing: Impulse.tightGap
        ImpulseText {
            Layout.fillWidth: true
            text: row.label
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: Impulse.muted
        }
        ImpulseText {
            Layout.fillWidth: true
            text: row.value
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
            color: Impulse.ink
        }
    }

    ContentSection {
        icon: "monitor_heart"
        title: Translation.tr("Session health")
        description: page.report.error || page.report.errors || ""
        Reading {
            label: "Hyprland  ·  " + (page.report.qs || "Quickshell")
            value: (page.report.hypr || "…") + "   ·   Qt " + (page.report.qt || "…") +
                (page.report.compatible ? " ✓" : page.report.qt ? "  " + Translation.tr("Rebuild required") : "") +
                "   ·   " + (page.report.shell || "…")
        }
        Reading { label: "GPU"; value: [page.report.gpu, page.report.events].filter(Boolean).join("\n") || "—" }
        Reading {
            label: "libinput " + (page.report.libinput || "")
            value: page.report.taps === false ? Translation.tr("Tap to click is disabled") :
                page.report.taps === true ? Translation.tr("Tap to click is enabled") : "—"
        }
        Reading {
            label: Translation.tr("Conflicting shortcuts")
            value: page.report.conflicts?.join("   ·   ") || (page.report.conflicts ? Translation.tr("None detected") : "…")
        }
        RippleButtonWithIcon {
            mainText: Translation.tr("Refresh")
            materialIcon: "refresh"
            enabled: !probe.running && !screens.running
            onClicked: page.refresh()
        }
    }
    ContentSection {
        icon: "battery_saver"
        title: Translation.tr("Adaptive effects")
        ConfigSwitch {
            text: Translation.tr("Reduce effects on battery")
            buttonIcon: "battery_saver"
            checked: Config.options.desktop.batteryEffects
            onCheckedChanged: Config.options.desktop.batteryEffects = checked
        }
        ConfigSwitch {
            text: Translation.tr("Detect Steam game windows")
            buttonIcon: "sports_esports"
            checked: Config.options.desktop.steamGames
            onCheckedChanged: Config.options.desktop.steamGames = checked
        }
    }
    ContentSection {
        icon: "desktop_windows"
        title: Translation.tr("Display profiles")
        description: page.display.error || ((page.display.names || "…") + "   ·   " +
            (page.display.profile ? Translation.tr("Saved") : Translation.tr("No saved layout")))
        ConfigSwitch {
            text: Translation.tr("Restore a saved layout when screens change")
            buttonIcon: "monitor"
            checked: Config.options.desktop.autoDisplays
            onCheckedChanged: Config.options.desktop.autoDisplays = checked
        }
        Flow {
            Layout.fillWidth: true
            spacing: Impulse.iconGap
            RippleButtonWithIcon {
                mainText: Translation.tr("Save current layout")
                materialIcon: "save"
                onClicked: page.action("display", "profile", "save")
            }
            RippleButtonWithIcon {
                mainText: Translation.tr("Forget layout")
                materialIcon: "delete"
                enabled: !!page.display.profile
                onClicked: page.action("display", "profile", "forget")
            }
        }
    }
    ContentSection {
        icon: "restart_alt"
        title: Translation.tr("Restart a component")
        description: page.feedback
        Flow {
            Layout.fillWidth: true
            spacing: Impulse.iconGap
            Repeater {
                model: [
                    ["bar", "toolbar", Translation.tr("Bar")],
                    ["sidebars", "side_navigation", Translation.tr("Sidebars")],
                    ["overview", "apps", Translation.tr("Overview")],
                    ["wallpaper", "wallpaper", Translation.tr("Wallpaper")],
                    ["notifications", "notifications", Translation.tr("Notifications")]
                ]
                delegate: RippleButtonWithIcon {
                    required property var modelData
                    mainText: modelData[2]
                    materialIcon: modelData[1]
                    onClicked: page.action("desktop", "recover", modelData[0])
                }
            }
        }
    }
    ContentSection {
        icon: "history"
        title: Translation.tr("Hyprland crash history")
        Reading {
            label: Translation.tr("Recent local reports")
            value: page.report.crashes?.join("\n") || "—"
        }
    }
}
