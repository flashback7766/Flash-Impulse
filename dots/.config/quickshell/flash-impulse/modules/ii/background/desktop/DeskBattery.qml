pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import qs.services

DeskSurface {
    id: root
    implicitWidth: 210
    implicitHeight: 105

    readonly property real level: Battery.available ? Math.max(0, Math.min(1, Battery.percentage)) : 0
    readonly property bool low: Battery.available && Battery.isLowAndNotCharging
    readonly property color tint: low ? Appearance.colors.colError : root.accent
    readonly property bool stacked: height > 160 && (settings.arrangement === 2 || !settings.arrangement && width < height * 1.32)
    readonly property bool bar: settings.gauge === 1
    readonly property bool expanded: !stacked && width > 420 && Battery.available && settings.health && Battery.health > 0
    readonly property string statusText: {
        if (!Battery.available) return Translation.tr("No battery")
        if (Battery.isCharging) return Translation.tr("Charging")
        if (Battery.isFullAndPluggedIn) return Translation.tr("Fully charged")
        if (Battery.isPluggedIn) return Translation.tr("Plugged in")
        if (low) return Translation.tr("Low battery")
        return Translation.tr("On battery")
    }
    readonly property string eta: {
        const seconds = Battery.isCharging ? Battery.timeToFull : Battery.onBatteryPower ? Battery.timeToEmpty : 0
        if (!Battery.available || seconds <= 0) return ""
        const minutes = Math.max(1, Math.round(seconds / 60))
        return (minutes >= 60 ? Math.floor(minutes / 60) + Translation.tr("h") + " " : "")
            + minutes % 60 + Translation.tr("m")
    }
    readonly property string rate: Battery.available && Math.abs(Battery.energyRate) >= 0.1
        ? Math.abs(Battery.energyRate).toFixed(1) + " W" : ""

    component PowerLine: DeskText {
        widget: root
        Layout.fillWidth: true
        horizontalAlignment: root.stacked ? Text.AlignHCenter : Text.AlignLeft
        fontSizeMode: Text.HorizontalFit
        minimumPixelSize: 11
        visible: !!text
    }

    Item {
        id: content
        anchors.fill: parent
        anchors.margins: root.inset
        anchors.bottomMargin: root.inset + (root.bar ? root.gap + 6 : 0)
        Item {
            id: dial
            width: Math.max(0, Math.floor(root.stacked
                ? Math.min(parent.width, parent.height - info.height - root.gap, 370)
                : Math.min(parent.height, parent.width * 0.46, 370)))
            height: width
            x: root.stacked ? Math.round((parent.width - width) / 2) : 0
            y: Math.round((parent.height - height - (root.stacked ? info.height + root.gap : 0)) / 2)

            // One small, static dial. Repaint only on a battery, theme or size change.
            Canvas {
                id: ticks
                anchors.fill: parent
                visible: !root.bar
                readonly property color foreground: root.tint
                readonly property color idle: Qt.alpha(root.ink, 0.16)
                readonly property real level: root.level
                onLevelChanged: requestPaint()
                onForegroundChanged: requestPaint()
                onIdleChanged: requestPaint()
                onPaint: {
                    const ctx = getContext("2d")
                    ctx.clearRect(0, 0, width, height)
                    const r = width / 2
                    if (r <= 0) return
                    const n = width < 100 ? 32 : 48
                    ctx.lineCap = "round"
                    ctx.lineWidth = Math.max(1.5, r * 2.75 / n)
                    for (let i = 0; i < n; ++i) {
                        const angle = (128 + 284 * i / (n - 1)) * Math.PI / 180
                        const dx = Math.cos(angle), dy = Math.sin(angle)
                        const len = i % 4 === 0 ? 0.75 : 0.81
                        ctx.strokeStyle = i < Math.round(n * level) ? foreground : idle
                        ctx.beginPath()
                        ctx.moveTo(r + dx * r * len, r + dy * r * len)
                        ctx.lineTo(r + dx * r * 0.94, r + dy * r * 0.94)
                        ctx.stroke()
                    }
                }
            }
            DeskText {
                widget: root
                anchors.centerIn: parent
                width: parent.width * (root.bar ? 1 : 0.72)
                horizontalAlignment: Text.AlignHCenter
                text: Battery.available ? Math.round(root.level * 100) + "%" : "—"
                weight: 680
                font.pixelSize: Math.max(12, Math.round(parent.width * (root.bar ? 0.42 : 0.31) * root.textScale))
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 12
                font.features: ({ "tnum": 1 })
            }
            MaterialSymbol {
                visible: root.settings.icon && !root.bar
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Math.round(parent.height * 0.025)
                iconSize: Math.max(16, Math.round(parent.width * 0.052) * 4)
                fill: 1
                text: !Battery.available || root.low ? "battery_alert" : Battery.isCharging ? "bolt"
                    : Battery.isPluggedIn ? "power" : Icons.getBatteryIcon(Math.round(root.level * 100))
                color: root.tint
            }
        }

        ColumnLayout {
            id: info
            width: root.stacked ? parent.width : parent.width - dial.width - 2 * root.gap - (root.expanded ? health.width : 0)
            x: root.stacked ? 0 : dial.width + 2 * root.gap
            y: Math.round(root.stacked ? dial.y + dial.height + root.gap : (parent.height - height) / 2)
            spacing: root.gap
            PowerLine {
                text: root.statusText
                font.pixelSize: root.titleSize
                weight: 660
                color: root.low ? root.tint : root.ink
            }
            PowerLine {
                text: [root.settings.eta ? root.eta : "",
                    root.settings.watts && (!root.settings.eta || !root.eta || info.width >= 105) ? root.rate : ""
                ].filter(Boolean).join("  ·  ")
                font.pixelSize: root.bodySize
                color: root.muted
            }
            PowerLine {
                visible: !root.expanded && root.settings.health && root.height >= 196 && Battery.available && Battery.health > 0
                text: Translation.tr("Health") + "  " + Math.round(Battery.health) + "%"
                font.pixelSize: root.captionSize
                color: root.muted
            }
        }
        Column {
            id: health
            visible: root.expanded
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width * 0.26
            spacing: Impulse.tightGap
            DeskText {
                widget: root
                width: parent.width
                horizontalAlignment: Text.AlignRight
                font.pixelSize: root.titleSize
                weight: 670
                text: Math.round(Battery.health) + "%"
            }
            DeskText {
                widget: root
                width: parent.width
                horizontalAlignment: Text.AlignRight
                font.pixelSize: root.captionSize
                text: Translation.tr("Health")
                color: root.muted
            }
        }
    }
    Rectangle {
        visible: root.bar && Battery.available
        x: root.inset
        y: root.height - root.inset - height
        width: root.width - 2 * root.inset
        height: 6
        radius: 3
        color: Qt.alpha(root.ink, 0.15)
        Rectangle {
            color: root.tint
            height: parent.height
            width: parent.width * root.level
            radius: 3
            Behavior on width { enabled: !root.editing; ImpulseMove { time: 245 } }
        }
    }
}
