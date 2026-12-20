import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import qs.services

Item {
    id: root
    required property bool editing

    implicitWidth: 230
    implicitHeight: 144

    readonly property real cpuPercent: Math.max(0, Math.min(100,
        Math.round(ResourceUsage.cpuUsage * 100)))
    readonly property real ramPercent: Math.max(0, Math.min(100,
        Math.round(ResourceUsage.memoryUsedPercentage * 100)))
    readonly property bool gpuAvailable: ResourceUsage.gpuDetected
    readonly property real gpuPercent: gpuAvailable
        ? Math.max(0, Math.min(100, Math.round(ResourceUsage.gpuUsage))) : 0

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Impulse.cardInset
        spacing: Impulse.gap

        component MeterRow: ColumnLayout {
            id: meter
            property string label
            property string symbol
            property real percent: 0
            property color tint: Impulse.warm
            property bool available: true

            spacing: 5

            RowLayout {
                Layout.fillWidth: true
                spacing: Impulse.iconGap

                MaterialSymbol {
                    text: meter.symbol
                    iconSize: 16
                    color: meter.available ? meter.tint : Impulse.muted
                    Layout.alignment: Qt.AlignVCenter
                }

                ImpulseText {
                    text: meter.label
                    color: Impulse.muted
                    font.pixelSize: 11
                    font.letterSpacing: 0.6
                    weight: 650
                    Layout.fillWidth: true
                }

                ImpulseText {
                    text: meter.available ? Math.round(meter.percent) + "%" : Translation.tr("N/A")
                    color: meter.available ? Impulse.ink : Impulse.muted
                    font.pixelSize: 13
                    font.features: ({ "tnum": 1 })
                    weight: 650
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 5
                radius: height / 2
                color: Impulse.field

                Rectangle {
                    width: meter.available ? parent.width * Math.max(0, Math.min(1, meter.percent / 100)) : 0
                    height: parent.height
                    radius: parent.radius
                    color: meter.tint
                }
            }
        }

        MeterRow {
            Layout.fillWidth: true
            Layout.fillHeight: true
            label: "CPU"
            symbol: "memory"
            percent: root.cpuPercent
            tint: Impulse.warm
        }

        MeterRow {
            Layout.fillWidth: true
            Layout.fillHeight: true
            label: "RAM"
            symbol: "planner_review"
            percent: root.ramPercent
            tint: Impulse.dark ? "#b1d8bc" : "#427654"
        }

        MeterRow {
            Layout.fillWidth: true
            Layout.fillHeight: true
            label: "GPU"
            symbol: "developer_board"
            percent: root.gpuPercent
            tint: Impulse.blue
            available: root.gpuAvailable
        }
    }
}
