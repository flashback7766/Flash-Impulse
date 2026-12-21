pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import qs.modules.common
import qs.modules.common.widgets
import qs.services

DeskSurface {
    id: root

    property var result: []
    readonly property var modules: ["os", "kernel", "uptime", "cpu", "memory", "swap"]
    readonly property bool anyFields: modules.some(name => settings[name])
    readonly property var lines: result.filter((row, index) => settings[modules[index]])
    property bool unavailable: false

    function refresh() {
        if (visible && !fetch.running) fetch.running = true
    }
    function fieldName(line: string): string {
        const at = line.indexOf(": ")
        return at < 0 ? line : line.slice(0, at)
    }
    function fieldValue(line: string): string {
        const at = line.indexOf(": ")
        return at < 0 ? "" : line.slice(at + 2)
    }

    // No shell or user config. Only local modules, with no network discovery.
    Process {
        id: fetch
        command: ["timeout", "4", "fastfetch", "--config", "none", "--pipe", "true",
                  "--logo", "none", "--structure", "OS:Kernel:Uptime:CPUUsage:Memory:Swap"]
        stdout: StdioCollector {
            onStreamFinished: {
                const rows = text.trim().split("\n").filter(s => s.includes(": "))
                if (rows.length) root.result = rows.slice(0, 6)
            }
        }
        onExited: code => root.unavailable = code !== 0
    }
    Timer {
        interval: root.settings.interval * 1000
        running: root.visible && root.anyFields && !root.unavailable
        triggeredOnStart: true
        repeat: true
        onTriggered: root.refresh()
    }

    readonly property int count: root.lines.length
    readonly property bool hasData: !root.unavailable && count > 0
    readonly property real captionHeight: Math.ceil(root.captionSize * 1.4)
    readonly property real headerHeight: root.settings.header ? root.controlSize + root.gap : 0
    readonly property int gridColumns: width >= 474 && (root.settings.arrangement === 2 || root.wide) ? 2 : 1
    readonly property int gridRows: Math.ceil(count / gridColumns)
    readonly property bool stacked: hasData && root.settings.arrangement !== 1
        && (root.settings.arrangement === 2 || root.wide || root.tall)
        && root.height - 2 * root.inset - headerHeight >= gridRows * (captionHeight + 16) + (gridRows - 1) * Impulse.textGap
    readonly property real tableRowHeight: Math.max(0,
        (root.height - 2 * root.inset - headerHeight
            - (Math.max(1, count) - 1) * Impulse.textGap) / Math.max(1, count))
    readonly property int tableCaptionSize: Math.max(9, Math.min(root.captionSize, Math.floor(tableRowHeight / 1.4)))
    readonly property int tableBodySize: Math.max(10, Math.min(root.bodySize, Math.floor(tableRowHeight / 1.4)))

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: root.inset
        spacing: root.gap

        RowLayout {
            visible: root.settings.header
            Layout.fillWidth: true
            spacing: Impulse.iconGap
            MaterialSymbol {
                Layout.alignment: Qt.AlignVCenter
                text: "terminal"
                iconSize: Math.round(root.controlSize * 0.5)
                color: root.accent
            }
            DeskText {
                widget: root
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                text: "Fastfetch"
                font.pixelSize: root.titleSize
                weight: 700
            }
            ImpulseButton {
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: root.controlSize
                implicitHeight: root.controlSize
                enabled: !root.editing && root.anyFields && !fetch.running
                Accessible.name: Translation.tr("Refresh")
                onClicked: root.refresh()
                MaterialSymbol {
                    anchors.centerIn: parent
                    text: "refresh"
                    iconSize: Math.round(root.controlSize * 0.5)
                    color: root.muted
                }
            }
        }

        DeskText {
            widget: root
            visible: !root.hasData
            Layout.fillWidth: true
            Layout.fillHeight: true
            verticalAlignment: Text.AlignVCenter
            font.pixelSize: root.bodySize
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 11
            elide: Text.ElideRight
            color: root.muted
            text: !root.anyFields ? Translation.tr("No fields selected") : root.unavailable ? Translation.tr("Fastfetch unavailable") : "…"
        }

        // Spacious: key above value, 2 columns when wide, 6 rows when tall.
        GridLayout {
            visible: root.stacked
            Layout.fillWidth: true
            Layout.fillHeight: true
            columns: root.gridColumns
            columnSpacing: root.gap
            rowSpacing: Impulse.textGap

            Repeater {
                model: root.stacked ? root.lines.length : 0
                delegate: ColumnLayout {
                    id: entry
                    required property int index
                    readonly property string line: root.lines[index] ?? ""
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 0
                    Layout.preferredHeight: 0
                    spacing: Impulse.textGap

                    DeskText {
                        widget: root
                        Layout.fillWidth: true
                        Layout.preferredHeight: root.captionHeight
                        text: root.fieldName(entry.line)
                        familyOverride: root.settings.font || Appearance.font.family.monospace
                        font.pixelSize: root.captionSize
                        weight: 600
                        color: root.accent
                        verticalAlignment: Text.AlignVCenter
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: 9
                        elide: Text.ElideRight
                    }
                    DeskText {
                        widget: root
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        text: root.fieldValue(entry.line)
                        font.pixelSize: root.bodySize
                        weight: 600
                        verticalAlignment: Text.AlignTop
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: Math.max(10, Math.round(root.bodySize * 0.7))
                        elide: Text.ElideRight
                    }
                }
            }
        }

        // Compact: monospaced key/value table with an aligned field column.
        GridLayout {
            visible: !root.stacked && root.hasData
            Layout.fillWidth: true
            Layout.fillHeight: true
            columns: 2
            columnSpacing: root.gap
            rowSpacing: Impulse.textGap

            Repeater {
                model: root.stacked ? 0 : root.lines.length * 2
                delegate: DeskText {
                    widget: root
                    id: cell
                    required property int index
                    readonly property bool isKey: index % 2 === 0
                    readonly property string line: root.lines[Math.floor(index / 2)] ?? ""
                    Layout.fillWidth: !isKey
                    Layout.fillHeight: true
                    Layout.alignment: Qt.AlignVCenter
                    familyOverride: root.settings.font || Appearance.font.family.monospace
                    font.pixelSize: isKey ? root.tableCaptionSize : root.tableBodySize
                    color: isKey ? root.accent : root.ink
                    verticalAlignment: Text.AlignVCenter
                    fontSizeMode: isKey ? Text.FixedSize : Text.HorizontalFit
                    minimumPixelSize: Math.max(10, Math.round(root.tableBodySize * 0.65))
                    elide: Text.ElideRight
                    text: isKey ? root.fieldName(line) : root.fieldValue(line)
                }
            }
        }
    }
}
