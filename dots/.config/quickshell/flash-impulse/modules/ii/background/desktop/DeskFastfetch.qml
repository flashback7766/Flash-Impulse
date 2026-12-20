pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import qs.modules.common
import qs.modules.common.widgets
import qs.services

Item {
    id: root
    required property bool editing
    property var lines: []
    property bool unavailable: false

    function refresh() {
        if (visible && !fetch.running) fetch.running = true
    }

    // No shell or user config. Only local modules, with no network discovery.
    Process {
        id: fetch
        command: ["timeout", "4", "fastfetch", "--config", "none", "--pipe", "true",
                  "--logo", "none", "--structure", "OS:Kernel:Uptime:CPUUsage:Memory:Swap"]
        stdout: StdioCollector {
            onStreamFinished: {
                const rows = text.trim().split("\n").filter(s => s.includes(": "))
                if (rows.length) root.lines = rows.slice(0, 6)
            }
        }
        onExited: code => root.unavailable = code !== 0
    }
    Timer {
        interval: 10000
        running: root.visible && !root.unavailable
        triggeredOnStart: true
        repeat: true
        onTriggered: root.refresh()
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Impulse.cardInset
        spacing: 2
        RowLayout {
            Layout.fillWidth: true
            spacing: Impulse.iconGap
            MaterialSymbol { text: "terminal"; iconSize: 18; color: Impulse.accent }
            ImpulseText { text: "Fastfetch"; weight: 640; Layout.fillWidth: true }
            ImpulseButton {
                implicitWidth: 36
                implicitHeight: 32
                enabled: !root.editing && !fetch.running
                Accessible.name: Translation.tr("Refresh")
                onClicked: root.refresh()
                MaterialSymbol { anchors.centerIn: parent; text: "refresh"; iconSize: 17; color: Impulse.muted }
            }
        }
        ImpulseText {
            visible: root.unavailable || !root.lines.length
            Layout.fillHeight: true
            Layout.fillWidth: true
            verticalAlignment: Text.AlignVCenter
            text: root.unavailable ? Translation.tr("Fastfetch unavailable") : "…"
            color: Impulse.muted
        }
        Repeater {
            model: root.unavailable ? [] : root.lines
            delegate: RowLayout {
                required property string modelData
                readonly property int splitAt: modelData.indexOf(": ")
                Layout.fillHeight: true
                Layout.fillWidth: true
                ImpulseText {
                    text: parent.modelData.slice(0, parent.splitAt)
                    font.family: Appearance.font.family.monospace
                    font.pixelSize: 12
                    color: Impulse.accent
                    Layout.preferredWidth: 74
                }
                ImpulseText {
                    text: parent.modelData.slice(parent.splitAt + 2)
                    font.family: Appearance.font.family.monospace
                    font.pixelSize: 12
                    Layout.fillWidth: true
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: 10
                }
            }
        }
    }
}
