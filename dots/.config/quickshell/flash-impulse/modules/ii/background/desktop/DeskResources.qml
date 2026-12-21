pragma ComponentBehavior: Bound
import QtQuick
import qs.modules.common
import qs.modules.common.widgets
import qs.services

DeskSurface {
    id: root
    implicitWidth: 230
    implicitHeight: 144

    // Use the histories already sampled for the bar. No per-widget polling.
    readonly property bool wantsVram: ResourceUsage.gpuDetected && ResourceUsage.vramTotal > 0
    readonly property bool autoColumns: width >= 384 && width >= 1.95 * height
    readonly property bool showVram: wantsVram && (settings.vram === 1
        || !settings.vram && (autoColumns ? width >= 560 : height >= 256))
    readonly property bool showCpu: settings.cpu
    readonly property int count: Number(showCpu) + Number(settings.ram) + Number(settings.gpu) + Number(showVram)
    readonly property bool columns: width >= count * 92 && (settings.arrangement === 2 || !settings.arrangement && autoColumns)
    readonly property int spacing: columns ? inset : Math.min(gap, Math.round(height / Math.max(count, 1) / 5))

    DeskText {
        widget: root
        visible: !root.count
        anchors.fill: parent
        anchors.margins: root.inset
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        text: Translation.tr("No fields selected")
        color: root.muted
    }

    component Metric: Item {
        id: meter
        required property int slot
        required property string label
        required property color tint
        required property real level
        required property list<real> history
        property string detail
        property bool available: true

        readonly property bool below: root.settings.charts && (root.columns || height >= 76)
        readonly property int numberSize: Math.max(16, Math.min(44, Math.round(root.fitScale * (
            below ? Math.min(height * 0.31, width * 0.21) : Math.min(height * 0.52, width * 0.21)))))
        readonly property int labelSize: Math.max(root.captionSize, Math.round(numberSize * 0.49))
        width: root.columns ? (parent.width - (root.count - 1) * root.spacing) / Math.max(root.count, 1) : parent.width
        height: root.columns ? parent.height : (parent.height - (root.count - 1) * root.spacing) / Math.max(root.count, 1)
        x: root.columns ? slot * (width + root.spacing) : 0
        y: root.columns ? 0 : slot * (height + root.spacing)

        Item {
            id: heading
            width: parent.width
            anchors.verticalCenter: meter.below ? undefined : parent.verticalCenter
            height: meter.below ? Math.ceil(meter.numberSize * 1.26) : parent.height
            DeskText {
                widget: root
                id: name
                anchors.verticalCenter: parent.verticalCenter
                text: meter.label
                font.pixelSize: meter.labelSize
                font.letterSpacing: 0.55
                weight: 690
                color: meter.available ? meter.tint : root.muted
            }
            DeskText {
                widget: root
                id: info
                anchors.left: name.right
                anchors.leftMargin: root.gap
                anchors.verticalCenter: parent.verticalCenter
                visible: root.settings.detail && meter.available && !!text && (meter.below
                    ? parent.width > meter.numberSize * 3 + root.captionSize * 9
                    : parent.width >= 280)
                text: meter.detail
                font.pixelSize: root.captionSize
                color: root.muted
                font.features: ({ "tnum": 1 })
            }
            DeskText {
                widget: root
                id: value
                anchors.verticalCenter: parent.verticalCenter
                anchors.right: parent.right
                text: meter.available ? Math.round(100 * Math.max(0, Math.min(1, meter.level))) + "%" : "—"
                font.pixelSize: meter.numberSize
                weight: 660
                font.features: ({ "tnum": 1 })
            }
        }

        Item {
            visible: meter.available && root.settings.charts
            x: meter.below ? 0 : Math.round(meter.labelSize * 3.25) + (info.visible ? root.captionSize * 5 : 0) + root.gap
            y: meter.below ? heading.height + Impulse.tightGap : Math.round(parent.height * 0.12)
            width: meter.below ? parent.width : Math.max(0, parent.width - x - Math.ceil(meter.numberSize * 2.8) - root.gap)
            height: Math.max(0, parent.height - y - (meter.below ? 0 : y))
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 1
                color: Qt.alpha(root.ink, 0.12)
            }
            Graph {
                anchors.fill: parent
                values: visible ? meter.history : []
                color: meter.tint
                fillOpacity: 0.16
            }
        }
    }

    Item {
        anchors.fill: parent
        anchors.margins: root.inset
        Metric {
            visible: root.showCpu
            slot: 0
            label: "CPU"
            tint: root.accent
            level: ResourceUsage.cpuUsage
            history: ResourceUsage.cpuUsageHistory
            detail: ResourceUsage.cpuTemp > 0 ? ResourceUsage.cpuTemp + "°C" : ""
        }
        Metric {
            visible: root.settings.ram
            slot: Number(root.showCpu)
            label: "RAM"
            tint: root.settings.ramColor || (Impulse.dark ? "#b1d8bc" : "#326646")
            level: ResourceUsage.memoryUsedPercentage
            history: ResourceUsage.memoryUsageHistory
            detail: ResourceUsage.kbToGbString(ResourceUsage.memoryUsed)
        }
        Metric {
            visible: root.settings.gpu
            slot: Number(root.showCpu) + Number(root.settings.ram)
            label: "GPU"
            tint: root.settings.gpuColor || Impulse.blue
            available: ResourceUsage.gpuDetected
            level: ResourceUsage.gpuUsage / 100
            history: ResourceUsage.gpuUsageHistory
            detail: ResourceUsage.gpuTemp > 0 ? ResourceUsage.gpuTemp + "°C" : ""
        }
        Metric {
            visible: root.showVram
            slot: root.count - 1
            label: "VRAM"
            tint: root.settings.vramColor || (Impulse.dark ? "#d2b8fb" : "#694094")
            level: ResourceUsage.vramUsedPercentage
            history: visible ? ResourceUsage.vramUsageHistory : []
            detail: (ResourceUsage.vramUsed / 1073741824).toFixed(1) + " GB"
        }
    }
}
