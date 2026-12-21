pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.ii.overlay

StyledOverlayWidget {
    id: root
    minimumWidth: 300
    minimumHeight: 200

    // Keep the three existing tab indices stable for saved layouts.
    readonly property var tabs: [
        { icon: "memory", name: Translation.tr("CPU") },
        { icon: "planner_review", name: Translation.tr("RAM") },
        { icon: "swap_horiz", name: Translation.tr("Swap") },
        { icon: "developer_board", name: "GPU" },
        { icon: "lan", name: Translation.tr("Network") }
    ]
    readonly property int selected: tabBar.currentIndex
    readonly property bool network: selected === 4
    readonly property var samples: {
        switch (selected) {
        case 0: return ResourceUsage.cpuUsageHistory;
        case 1: return ResourceUsage.memoryUsageHistory;
        case 2: return ResourceUsage.swapUsageHistory;
        case 3: return ResourceUsage.gpuUsageHistory;
        case 4: return ResourceUsage.downloadHistory;
        default: return [];
        }
    }
    readonly property var sent: network ? ResourceUsage.uploadHistory : []
    readonly property real peak: network ? Math.max(1000, ...samples, ...sent) : 1
    readonly property string detail: {
        switch (selected) {
        case 0: return ResourceUsage.maxAvailableCpuString === "--" ? "" : Translation.tr("of %1").arg(ResourceUsage.maxAvailableCpuString);
        case 1: return Translation.tr("of %1").arg(ResourceUsage.maxAvailableMemoryString);
        case 2: return Translation.tr("of %1").arg(ResourceUsage.maxAvailableSwapString);
        case 3: return [
            ResourceUsage.gpuTemp > 0 ? ResourceUsage.gpuTemp + " °C" : "",
            ResourceUsage.gpuFreqMhz > 0 ? Math.round(ResourceUsage.gpuFreqMhz) + " MHz" : ""
        ].filter(Boolean).join("\n");
        default: return "";
        }
    }
    contentItem: OverlayBackground {
        radius: root.contentRadius
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Impulse.tightGap
            spacing: 0
            SecondaryTabBar {
                id: tabBar
                currentIndex: Math.max(0, Math.min(root.tabs.length - 1, root.persistentStateEntry.tabIndex))
                onCurrentIndexChanged: {
                    if (count === root.tabs.length && currentIndex >= 0)
                        root.persistentStateEntry.tabIndex = currentIndex;
                }
                Repeater {
                    model: root.tabs
                    delegate: SecondaryTabButton {
                        required property var modelData
                        buttonIcon: tabBar.width >= 450 ? modelData.icon : ""
                        buttonText: modelData.name
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.margins: Impulse.controlInset
                spacing: Impulse.groupGap
                ColumnLayout {
                    visible: !root.network
                    Layout.preferredWidth: 90
                    Layout.alignment: Qt.AlignTop
                    spacing: Impulse.tightGap
                    ImpulseText {
                        text: root.samples.length ? (root.samples[root.samples.length - 1] * 100).toFixed(1) + "%" : "—"
                        Layout.maximumWidth: 90
                        font.pixelSize: 21
                        weight: 620
                        font.features: ({ "tnum": 1 })
                    }
                    ImpulseText {
                        text: root.detail
                        color: Impulse.muted
                        font.pixelSize: 13
                    }
                }
                ColumnLayout {
                    visible: root.network
                    Layout.preferredWidth: 101
                    spacing: Impulse.iconGap
                    Repeater {
                        model: 2
                        ColumnLayout {
                            id: flow
                            required property int index
                            readonly property bool incoming: index === 0
                            readonly property var speed: !root.network ? undefined :
                                incoming ? ResourceUsage.networkSample?.down : ResourceUsage.networkSample?.up
                            spacing: 1
                            ImpulseText {
                                text: flow.incoming ? Translation.tr("↓ Receive") : Translation.tr("↑ Send")
                                color: flow.incoming ? Impulse.accent : Impulse.blue
                                font.pixelSize: 12
                            }
                            ImpulseText {
                                text: ResourceUsage.rate(flow.speed)
                                font.pixelSize: 16
                                weight: 630
                                font.features: ({ "tnum": 1 })
                            }
                        }
                    }
                    Item { Layout.fillHeight: true }
                    ImpulseText {
                        Layout.fillWidth: true
                        Layout.maximumWidth: 108
                        text: root.network ? ResourceUsage.networkSample?.device ?? "—" : ""
                        color: Impulse.muted
                        font.pixelSize: 12
                    }
                }
                Rectangle {
                    id: chart
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    color: Impulse.raised
                    radius: Impulse.controlRadius
                    Repeater {
                        model: 3
                        Rectangle {
                            required property int index
                            width: chart.width
                            height: 1
                            color: Impulse.line
                            opacity: 0.5
                            y: Math.round(chart.height * (index + 1) / 4)
                        }
                    }
                    Graph {
                        series: root.selected
                        anchors.fill: parent
                        anchors.margins: 3
                        anchors.topMargin: root.network ? 24 : 3
                        points: Math.max(2, ResourceUsage.historyLength)
                        fillOpacity: root.network ? 0.15 : 0.26
                        alignment: Graph.Alignment.Right
                        values: root.network ? root.samples.map(v => v / root.peak) : root.samples
                        color: Impulse.accent
                    }
                    Graph {
                        series: root.selected
                        anchors.fill: parent
                        anchors.margins: 3
                        anchors.topMargin: 24
                        points: Math.max(2, ResourceUsage.historyLength)
                        fillOpacity: 0.15
                        alignment: Graph.Alignment.Right
                        visible: root.network
                        values: root.sent.map(v => v / root.peak)
                        color: Impulse.blue
                    }
                    ImpulseText {
                        anchors.centerIn: parent
                        visible: !root.samples.length
                        color: Impulse.muted
                        text: root.network && ResourceUsage.networkSample ? "…" : Translation.tr("No data")
                    }
                    ImpulseText {
                        anchors { right: parent.right; top: parent.top; margins: 6 }
                        visible: root.network && root.samples.length > 0
                        text: ResourceUsage.rate(root.peak)
                        color: Impulse.muted
                        font.pixelSize: 11
                    }
                }
            }
        }
    }
}
