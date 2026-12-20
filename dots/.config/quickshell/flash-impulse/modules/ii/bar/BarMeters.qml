pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import qs.services

MouseArea {
    id: root
    required property bool graphs
    implicitWidth: meters.implicitWidth
    implicitHeight: 36
    hoverEnabled: !Config.options.bar.tooltips.clickToShow

    component Reading: RowLayout {
        id: reading
        required property string label
        required property real percent
        required property var samples
        required property color tint
        spacing: 5
        StyledText {
            text: reading.label
            color: Appearance.colors.colSubtext
            font.pixelSize: 11
            font.weight: Font.DemiBold
        }
        Loader {
            visible: active
            active: root.graphs
            sourceComponent: Canvas {
                implicitWidth: 42
                implicitHeight: 18
                property var history: reading.samples
                property color strokeColor: reading.tint
                onHistoryChanged: requestPaint()
                onStrokeColorChanged: requestPaint()
                onPaint: {
                    const ctx = getContext("2d")
                    ctx.clearRect(0, 0, width, height)
                    const n = Math.min(history.length, 24)
                    ctx.beginPath()
                    for (let j = 0; j < n; ++j) {
                        const v = Math.min(1, Math.max(0, history[history.length - n + j]))
                        const x = j * width / Math.max(1, n - 1)
                        const y = height - 2 - v * (height - 4)
                        if (j === 0) ctx.moveTo(x, y)
                        else ctx.lineTo(x, y)
                    }
                    ctx.strokeStyle = strokeColor
                    ctx.lineWidth = 1.6
                    ctx.stroke()
                }
            }
        }
        StyledText {
            text: Math.round(reading.percent) + "%"
            font.pixelSize: 13
            font.weight: Font.DemiBold
        }
    }
    RowLayout {
        id: meters
        anchors.centerIn: parent
        spacing: 12
        Reading {
            label: "CPU"
            percent: 100 * (Config.options.bar.resources.cpuPerCoreSum ? ResourceUsage.cpuUsageSum : ResourceUsage.cpuUsage)
            samples: ResourceUsage.cpuUsageHistory
            tint: Appearance.colors.colPrimary
        }
        Reading {
            visible: ResourceUsage.gpuDetected && Config.options.bar.resources.showGpu
            label: "GPU"
            percent: ResourceUsage.gpuUsageEffective
            samples: ResourceUsage.gpuUsageHistory
            tint: Appearance.colors.colTertiary
        }
        Reading {
            label: "RAM"
            percent: 100 * ResourceUsage.memoryUsedPercentage
            samples: ResourceUsage.memoryUsageHistory
            tint: Appearance.colors.colSecondary
        }
    }
    ResourcesPopup { hoverTarget: root }
}
