pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import qs.services

MouseArea {
    id: root
    required property bool graphs
    required property real available
    readonly property var prefs: Config.options.bar.resources
    readonly property bool extraMemory: available >= (prefs.showNetworkSpeed ? 416 : 308) && prefs.showVram && ResourceUsage.gpuDetected && ResourceUsage.vramTotal > 0
    readonly property bool showGraphs: graphs && available >= (430 + (extraMemory ? 148 : 0) + (prefs.showNetworkSpeed ? 143 : 0))
    readonly property bool compact: dense || !showGraphs
    required property bool dense
    implicitWidth: outer.implicitWidth
    implicitHeight: Impulse.controlHeight
    hoverEnabled: !Config.options.bar.tooltips.clickToShow

    component Reading: RowLayout {
        id: reading
        required property string label
        required property int threshold
        property real load: percent
        readonly property bool warning: load >= threshold
        required property real percent
        required property var samples
        required property color tint
        property real displayed: percent
        Behavior on displayed { enabled: Impulse.continuous && reading.visible; ImpulseMove { time: 220 } }
        spacing: root.compact ? Impulse.tightGap : Impulse.iconGap
        ImpulseText {
            text: reading.label
            color: Impulse.muted
            font.pixelSize: root.compact ? 11 : 12
            font.letterSpacing: 0.32
            weight: 650
        }
        Loader {
            visible: active
            active: root.showGraphs && reading.visible && reading.samples.length > 0
            sourceComponent: Canvas {
                id: chart
                implicitWidth: 46
                implicitHeight: 20
                property var history: reading.samples
                property color strokeColor: reading.warning ? Appearance.colors.colError : reading.tint
                property real phase: 1
                onHistoryChanged: {
                    if (Impulse.continuous && visible && history.length > 24) advance.restart()
                    else requestPaint()
                }
                ImpulseMove { id: advance; target: chart; property: "phase"; from: 0; to: 1; time: 260 }
                onPhaseChanged: requestPaint()
                onStrokeColorChanged: requestPaint()
                onPaint: {
                    const ctx = getContext("2d")
                    ctx.clearRect(0, 0, width, height)
                    const n = Math.min(history.length, 24)
                    const offset = phase < 1 && history.length > n ? 1 - phase : 0
                    ctx.beginPath()
                    for (let j = offset ? -1 : 0; j < n; ++j) {
                        const v = Math.min(1, Math.max(0, history[history.length - n + j]))
                        const x = (j + offset) * width / Math.max(1, n - 1)
                        const y = height - 2 - v * (height - 4)
                        if (j === (offset ? -1 : 0)) ctx.moveTo(x, y)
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
            id: valueText
            TextMetrics {
                id: widest
                font: valueText.font
                text: reading.label === "CPU" && root.prefs.cpuPerCoreSum
                    ? Math.max(10, ResourceUsage.cpuCoreCount) * 100 + "%" : "100%"
            }
            text: Math.round(reading.displayed) + "%"
            color: reading.warning ? Appearance.colors.colError : Impulse.ink
            // Keep the tray still as utilization crosses a digit boundary.
            Layout.minimumWidth: Math.ceil(widest.advanceWidth) + 1
            Layout.maximumWidth: Layout.minimumWidth
            horizontalAlignment: Text.AlignLeft
            font.pixelSize: root.compact ? 12 : 13
            font.features: ({ "tnum": 1 })
            weight: 650
        }
    }
    RowLayout {
        id: outer
        anchors.centerIn: parent
        spacing: root.compact ? Impulse.gap : Impulse.groupGap
        BarNetworkRate {
            readonly property real room: root.available - meters.implicitWidth - outer.spacing
            compact: root.compact
            visible: root.prefs.showNetworkSpeed && room >= implicitWidth
        }
        RowLayout {
            id: meters
            spacing: root.compact ? Impulse.gap : Impulse.groupGap
            Reading {
                label: "CPU"
                visible: root.prefs.alwaysShowCpu || !MprisController.activePlayer?.trackTitle
                load: 100 * ResourceUsage.cpuUsage
                threshold: root.prefs.cpuWarningThreshold
                percent: 100 * (Config.options.bar.resources.cpuPerCoreSum ? ResourceUsage.cpuUsageSum : ResourceUsage.cpuUsage)
                samples: ResourceUsage.cpuUsageHistory
                tint: Impulse.accent
            }
            Reading {
                label: "RAM"
                threshold: root.prefs.memoryWarningThreshold
                percent: 100 * ResourceUsage.memoryUsedPercentage
                samples: ResourceUsage.memoryUsageHistory
                tint: Impulse.dark ? "#b1d8bc" : "#427654"
            }
            Reading {
                visible: ResourceUsage.gpuDetected && Config.options.bar.resources.showGpu
                label: "GPU"
                threshold: root.prefs.gpuWarningThreshold
                percent: ResourceUsage.gpuUsage
                samples: ResourceUsage.gpuUsageHistory
                tint: Impulse.blue
            }
            Reading {
                label: "VRAM"
                visible: root.extraMemory
                threshold: root.prefs.vramWarningThreshold
                percent: 100 * ResourceUsage.vramUsedPercentage
                samples: ResourceUsage.vramUsageHistory
                tint: Impulse.blue
            }
        }
    }
    ResourcesPopup { hoverTarget: root }
}
