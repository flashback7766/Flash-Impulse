pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import qs.services

// Only instantiated for an open popup. The bar already records every sample.
Item {
    id: root
    required property int availableWidth
    readonly property var prefs: Config.options.bar.resources
    readonly property bool narrow: availableWidth < 466
    readonly property int inset: Impulse.iconGap
    readonly property int gap: Impulse.groupGap
    property real entry: 0
    Component.onCompleted: entry = 1
    Behavior on entry { ImpulseMove { time: 350 } }
    readonly property color green: Impulse.dark ? "#b1d8bc" : "#326646"
    readonly property color violet: Impulse.dark ? "#d2b8fb" : "#694094"
    readonly property bool hasVram: ResourceUsage.vramTotal > 0
    readonly property bool hasSwap: ResourceUsage.swapTotal > 0
    readonly property bool hasNet: prefs.showNetworkSpeed
    implicitWidth: Math.max(140, Math.min(availableWidth, narrow ? 310 : 516))
    implicitHeight: grid.implicitHeight + inset * 2

    function gb(kb) { return (kb / 1048576).toFixed(1) }
    function usedSize(kb) {
        if (kb > 0 && kb < 1024) return Math.ceil(kb) + " " + Translation.tr("KB")
        if (kb > 0 && kb < 104858) return Math.round(kb / 1024) + " " + Translation.tr("MB")
        return gb(kb)
    }
    function threads(n) {
        if (Translation.languageCode.startsWith("ru")) {
            const form = n % 100 >= 11 && n % 100 <= 14 ? 2
                : n % 10 === 1 ? 0 : n % 10 >= 2 && n % 10 <= 4 ? 1 : 2
            return [Translation.tr("%1 thread"), Translation.tr("%1 threads (few)"),
                Translation.tr("%1 threads")][form].arg(n)
        }
        return n === 1 ? Translation.tr("%1 thread").arg(n) : Translation.tr("%1 threads").arg(n)
    }
    function watts(value) { return value.toFixed(1) + " W" }
    function pair(a, b) { return [a, b].filter(Boolean).join("  ·  ") }

    component Caption: ImpulseTrackText {
        size: 13
        weight: 530
        minimumSize: 11
        distance: 4
        duration: 185
        numeric: true
        color: Impulse.muted
        visible: !!text
        Layout.minimumWidth: 0
    }

    component Detail: Item {
        id: line
        property string firstText
        property string secondText
        property bool primary: false
        property color labelColor: primary ? Impulse.ink : Impulse.muted
        visible: !!firstText || !!secondText
        Layout.fillWidth: true
        implicitHeight: 18
        Caption {
            text: line.firstText
            width: line.width - (rightLabel.visible ? rightLabel.width + Impulse.iconGap : 0)
            height: parent.height
            color: line.labelColor
        }
        Caption {
            id: rightLabel
            anchors.right: parent.right
            height: parent.height
            width: Math.min(implicitWidth, line.width * (line.firstText ? 0.54 : 1))
            alignment: Text.AlignRight
            text: line.secondText
        }
    }

    component Metric: ColumnLayout {
        id: metric
        required property string name
        required property string symbol
        required property color tint
        required property real fraction
        required property int threshold
        property real percent: fraction * 100
        property var history: null
        property var secondaryHistory: null
        property string device
        readonly property bool alert: fraction * 100 >= threshold
        property color tone: alert ? Impulse.danger : tint
        Behavior on tone { ColorAnimation { duration: Impulse.ms(175) } }
        property real delay: 0
        readonly property real entrance: Impulse.phase(root.entry, delay, delay + 0.62)
        opacity: 0.15 + 0.85 * entrance
        transform: Translate { y: (Config.options.bar.bottom ? 5 : -5) * (1 - metric.entrance) }
        readonly property bool network: !!device
        property real displayed: percent
        Behavior on displayed { enabled: Impulse.continuous; ImpulseMove { time: 225 } }
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.minimumWidth: 0
        Layout.alignment: Qt.AlignTop
        spacing: Impulse.tightGap
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 28
            spacing: Impulse.iconGap
            MaterialSymbol {
                text: metric.symbol
                iconSize: 18
                color: metric.tone
            }
            ImpulseText {
                text: metric.name
                weight: 690
                font.pixelSize: 14
                font.letterSpacing: 0.3
            }
            Item {
                Layout.leftMargin: Impulse.tightGap
                Layout.rightMargin: Impulse.tightGap
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                implicitHeight: 22
                Loader {
                    active: !!metric.history
                    anchors.fill: parent
                    sourceComponent: Graph {
                        values: metric.history ?? []
                        points: Math.min(values.length, 32)
                        alignment: Graph.Alignment.Right
                        color: metric.tone
                        fillOpacity: 0.13
                    }
                }
                Loader {
                    active: !!metric.secondaryHistory
                    anchors.fill: parent
                    sourceComponent: Graph {
                        values: metric.secondaryHistory ?? []
                        points: Math.min(values.length, 32)
                        alignment: Graph.Alignment.Right
                        color: Impulse.blue
                        fillOpacity: 0
                    }
                }
                Rectangle {
                    visible: !metric.history
                    width: parent.width
                    height: 5
                    radius: 3
                    anchors.verticalCenter: parent.verticalCenter
                    color: Impulse.field
                    Rectangle {
                        height: parent.height
                        width: parent.width * Math.max(0, Math.min(1, metric.displayed / 100)) * metric.entrance
                        radius: 3
                        color: metric.tone
                    }
                }
            }
            ImpulseText {
                Layout.preferredWidth: metric.network ? 72 : metric.name === "CPU" && root.prefs.cpuPerCoreSum ? 72 : 56
                Layout.minimumWidth: 0
                horizontalAlignment: Text.AlignRight
                font.pixelSize: metric.network ? 13 : 21
                minimumPixelSize: 12
                fontSizeMode: Text.HorizontalFit
                font.features: ({"tnum": 1})
                weight: metric.network ? 580 : 690
                color: metric.alert ? metric.tone : metric.network ? Impulse.muted : Impulse.ink
                text: metric.network ? metric.device : Math.round(metric.displayed) + "%"
            }
        }
    }

    component Capacity: Metric {
        id: cap
        required property real used
        required property real total
        property string kind
        property string speed
        fraction: total > 0 ? used / total : 0
        Detail {
            primary: true
            firstText: root.usedSize(cap.used) + " / " + root.gb(cap.total) + " " + Translation.tr("GB")
            secondText: Translation.tr("%1 GB free").arg(root.gb(Math.max(0, cap.total - cap.used)))
        }
        Detail { firstText: cap.kind; secondText: cap.speed }
    }

    component Separator: Rectangle {
        Layout.fillWidth: true
        Layout.columnSpan: grid.columns
        implicitHeight: 1
        color: Impulse.line
    }

    GridLayout {
        id: grid
        anchors.fill: parent
        anchors.margins: root.inset
        columns: root.narrow ? 1 : 2
        columnSpacing: 2 * root.gap + 1
        rowSpacing: root.gap

        Metric {
            name: "CPU"
            symbol: "memory"
            tint: Impulse.accent
            fraction: ResourceUsage.cpuUsage
            percent: (root.prefs.cpuPerCoreSum ? ResourceUsage.cpuUsageSum : fraction) * 100
            threshold: root.prefs.cpuWarningThreshold
            history: ResourceUsage.cpuUsageHistory
            Detail {
                primary: true
                firstText: root.pair(ResourceUsage.cpuTemp > 0 ? ResourceUsage.cpuTemp + "°C" : "",
                    ResourceUsage.cpuFreqGhz > 0 ? ResourceUsage.cpuFreqGhz.toFixed(2) + " GHz" : "")
                secondText: root.threads(ResourceUsage.cpuCoreCount)
            }
            Detail {
                firstText: ResourceUsage.cpuGovernor
                secondText: ResourceUsage.systemPowerW > 0
                    ? (ResourceUsage.systemPowerIsCharge ? Translation.tr("Charging") : Translation.tr("System"))
                        + "  " + root.watts(ResourceUsage.systemPowerW) : ""
            }
            Detail {
                firstText: ResourceUsage.cpuPowerW > 0 ? Translation.tr("CPU power") : ""
                secondText: ResourceUsage.cpuPowerW > 0 ? root.watts(ResourceUsage.cpuPowerW) : ""
            }
        }
        Capacity {
            delay: 0.06
            name: "RAM"
            symbol: "planner_review"
            tint: root.green
            threshold: root.prefs.memoryWarningThreshold
            used: ResourceUsage.memoryUsed
            total: ResourceUsage.memoryTotal
            kind: ResourceUsage.memoryType
            speed: ResourceUsage.memorySpeedMts > 0 ? ResourceUsage.memorySpeedMts + " MT/s" : ""
        }
        Separator { visible: ResourceUsage.gpuDetected || root.hasVram }
        Metric {
            visible: ResourceUsage.gpuDetected
            Layout.columnSpan: root.hasVram ? 1 : grid.columns
            delay: 0.12
            name: "GPU"
            symbol: "developer_board"
            tint: Impulse.blue
            fraction: ResourceUsage.gpuUsage / 100
            threshold: root.prefs.gpuWarningThreshold
            history: ResourceUsage.gpuUsageHistory
            Detail {
                primary: true
                firstText: root.pair(ResourceUsage.gpuTemp > 0 ? ResourceUsage.gpuTemp + "°C" : "",
                    ResourceUsage.gpuFreqMhz > 0 ? Math.round(ResourceUsage.gpuFreqMhz) + " MHz" : "")
                secondText: ResourceUsage.gpuType === "none" ? "" : ResourceUsage.gpuType.toUpperCase()
            }
            Detail {
                // PPT includes the CPU on APUs. Label it as package power.
                firstText: ResourceUsage.gpuPowerW > 0 ? (ResourceUsage.gpuPowerLabel === "PPT" ? "SoC" : "GPU")
                    + "  " + root.watts(ResourceUsage.gpuPowerW) : ""
                secondText: ResourceUsage.gpuVoltage > 0 ? ResourceUsage.gpuVoltage.toFixed(2) + " V" : ""
            }
        }
        Capacity {
            visible: root.hasVram
            Layout.columnSpan: ResourceUsage.gpuDetected ? 1 : grid.columns
            delay: 0.18
            name: "VRAM"
            symbol: "memory_alt"
            tint: root.violet
            threshold: root.prefs.vramWarningThreshold
            used: ResourceUsage.vramUsed / 1024
            total: ResourceUsage.vramTotal / 1024
            kind: ResourceUsage.vramType === "System" ? Translation.tr("Shared memory") : ResourceUsage.vramType
            speed: ResourceUsage.vramFreqMhz > 0 ? Math.round(ResourceUsage.vramFreqMhz) + " MHz" : ""
        }
        Separator { visible: root.hasNet || root.hasSwap }
        Metric {
            id: net
            delay: 0.24
            visible: root.hasNet
            Layout.columnSpan: root.hasSwap ? 1 : grid.columns
            name: ResourceUsage.networkLabel === "WIFI" ? "Wi-Fi" : ResourceUsage.networkLabel
            symbol: ResourceUsage.networkLabel === "WIFI" ? "wifi" : "lan"
            tint: root.green
            fraction: 0
            threshold: 101
            device: ResourceUsage.networkSample?.device || "—"
            readonly property var downloads: ResourceUsage.downloadHistory.slice(-32)
            readonly property var uploads: ResourceUsage.uploadHistory.slice(-32)
            readonly property real peak: Math.max(1, ...downloads, ...uploads)
            history: downloads.map(value => value / peak)
            secondaryHistory: uploads.map(value => value / peak)
            Detail {
                labelColor: root.green
                firstText: "↓  " + Translation.tr("Receive")
                secondText: ResourceUsage.rate(ResourceUsage.networkSample?.down)
            }
            Detail {
                labelColor: Impulse.blue
                firstText: "↑  " + Translation.tr("Send")
                secondText: ResourceUsage.rate(ResourceUsage.networkSample?.up)
            }
        }
        Capacity {
            visible: root.hasSwap
            Layout.columnSpan: root.hasNet ? 1 : grid.columns
            delay: 0.30
            name: Translation.tr("Swap")
            symbol: "swap_horiz"
            tint: Impulse.muted
            threshold: root.prefs.swapWarningThreshold
            used: ResourceUsage.swapUsed
            total: ResourceUsage.swapTotal
            kind: ResourceUsage.swapType
            speed: ResourceUsage.swapCompressionRatio > 0 ? ResourceUsage.swapCompressionRatio.toFixed(1) + "×" : ""
        }
    }
}
