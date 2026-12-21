pragma ComponentBehavior: Bound
import QtQuick
import qs.modules.common
import qs.modules.common.widgets
import qs.services

DeskSurface {
    id: root
    implicitWidth: 230
    implicitHeight: 144

    // The editor stores literal swatches. Evaluate them against the visible
    // card, so a transparent white fill doesn't force black text in dark mode.
    // This binding depends only on appearance, never on sensor samples.
    property int cardOpacity: settings.opacity
    // Reuse the shell's existing wallpaper sample. Never sample desktop
    // contents or start a second image decoder just to choose a text color.
    property color underlay: WallpaperSource.safePath && !WallpaperSource.video ? Appearance.wallpaperColor : Impulse.base
    readonly property color backdrop: Qt.tint(underlay, Qt.alpha(settings.background || Impulse.base, cardOpacity / 100))
    function linear(v: real): real {
        return v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4)
    }
    function luminance(c: color): real {
        return 0.2126 * linear(c.r) + 0.7152 * linear(c.g) + 0.0722 * linear(c.b)
    }
    readonly property real backgroundLuminance: luminance(backdrop)
    function contrast(c: color): real {
        const text = luminance(Qt.tint(backdrop, c)) + 0.05
        const surface = backgroundLuminance + 0.05
        return Math.max(text / surface, surface / text)
    }
    readonly property bool lightText: contrast("#ffffff") > contrast("#000000")
    function readable(chosen: var, fallback: color): color {
        if (chosen && contrast(chosen) >= 4.5) return chosen
        if (contrast(fallback) >= 4.5) return fallback
        return lightText ? "#ffffff" : "#000000"
    }
    readonly property color valueColor: readable(settings.ink, Impulse.ink)
    readonly property color detailColor: readable(muted, Impulse.muted)
    readonly property color cpuColor: readable(settings.accent, lightText ? "#ffa15f" : "#933c06")
    readonly property color ramColor: readable(settings.ramColor, lightText ? "#b1d8bc" : "#326646")
    readonly property color gpuColor: readable(settings.gpuColor, lightText ? "#adcff0" : "#244e72")
    readonly property color vramColor: readable(settings.vramColor, lightText ? "#d2b8fb" : "#694094")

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
        color: root.detailColor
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
                color: meter.available ? meter.tint : root.detailColor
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
                color: root.detailColor
                font.features: ({ "tnum": 1 })
            }
            DeskText {
                widget: root
                id: value
                color: root.valueColor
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
                color: Qt.alpha(root.valueColor, 0.12)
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
            tint: root.cpuColor
            level: ResourceUsage.cpuUsage
            history: ResourceUsage.cpuUsageHistory
            detail: ResourceUsage.cpuTemp > 0 ? ResourceUsage.cpuTemp + "°C" : ""
        }
        Metric {
            visible: root.settings.ram
            slot: Number(root.showCpu)
            label: "RAM"
            tint: root.ramColor
            level: ResourceUsage.memoryUsedPercentage
            history: ResourceUsage.memoryUsageHistory
            detail: ResourceUsage.kbToGbString(ResourceUsage.memoryUsed)
        }
        Metric {
            visible: root.settings.gpu
            slot: Number(root.showCpu) + Number(root.settings.ram)
            label: "GPU"
            tint: root.gpuColor
            available: ResourceUsage.gpuDetected
            level: ResourceUsage.gpuUsage / 100
            history: ResourceUsage.gpuUsageHistory
            detail: ResourceUsage.gpuTemp > 0 ? ResourceUsage.gpuTemp + "°C" : ""
        }
        Metric {
            visible: root.showVram
            slot: root.count - 1
            label: "VRAM"
            tint: root.vramColor
            level: ResourceUsage.vramUsedPercentage
            history: visible ? ResourceUsage.vramUsageHistory : []
            detail: (ResourceUsage.vramUsed / 1073741824).toFixed(1) + " GB"
        }
    }
}
