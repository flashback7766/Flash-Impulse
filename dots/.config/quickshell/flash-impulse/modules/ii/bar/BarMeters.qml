pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import qs.services

MouseArea {
    id: root
    required property bool graphs
    required property bool dense
    implicitWidth: meters.implicitWidth
    implicitHeight: 36
    hoverEnabled: !Config.options.bar.tooltips.clickToShow

    component Reading: RowLayout {
        id: reading
        required property string label
        required property real percent
        required property var samples
        required property color tint
        spacing: root.dense ? 3 : 5
        ImpulseText {
            text: reading.label
            color: Impulse.muted
            font.pixelSize: root.dense ? 11 : 12
            font.letterSpacing: 0.32
            weight: 650
        }
        Loader {
            visible: active
            active: root.graphs && root.visible
            sourceComponent: Canvas {
                implicitWidth: 46
                implicitHeight: 20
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
                    ctx.lineJoin = "round"
                    ctx.stroke()
                    ctx.lineTo(width, height)
                    ctx.lineTo(0, height)
                    ctx.closePath()
                    ctx.fillStyle = Qt.alpha(strokeColor, 0.12)
                    ctx.fill()
                }
            }
        }
        ImpulseText {
            text: Math.round(reading.percent) + "%"
            // Keep the tray still as utilization crosses a digit boundary.
            Layout.minimumWidth: reading.label === "CPU" && Config.options.bar.resources.cpuPerCoreSum ? (root.dense ? 40 : 46) : (root.dense ? 32 : 37)
            horizontalAlignment: Text.AlignLeft
            font.pixelSize: 13
            weight: 650
        }
    }
    RowLayout {
        id: meters
        anchors.centerIn: parent
        spacing: root.dense ? 9 : 16
        Reading {
            label: "CPU"
            percent: 100 * (Config.options.bar.resources.cpuPerCoreSum ? ResourceUsage.cpuUsageSum : ResourceUsage.cpuUsage)
            samples: ResourceUsage.cpuUsageHistory
            tint: Impulse.accent
        }
        Reading {
            visible: ResourceUsage.gpuDetected && Config.options.bar.resources.showGpu
            label: "GPU"
            percent: ResourceUsage.gpuUsageEffective
            samples: ResourceUsage.gpuUsageHistory
            tint: Impulse.blue
        }
        Reading {
            label: "RAM"
            percent: 100 * ResourceUsage.memoryUsedPercentage
            samples: ResourceUsage.memoryUsageHistory
            tint: Impulse.dark ? "#b1d8bc" : "#427654"
        }
    }
    ResourcesPopup { hoverTarget: root }
}
