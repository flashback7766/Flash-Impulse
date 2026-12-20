import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import qs.services

Item {
    id: root
    required property bool editing

    implicitWidth: 210
    implicitHeight: 105

    readonly property real level: Battery.available
        ? Math.max(0, Math.min(1, Battery.percentage)) : 0
    readonly property int percent: Math.round(level * 100)
    readonly property bool low: Battery.available && Battery.isLowAndNotCharging
    readonly property string statusText: {
        if (!Battery.available) return Translation.tr("No battery")
        if (Battery.isCharging) return Translation.tr("Charging")
        if (Battery.isFull || Battery.isFullAndPluggedIn) return Translation.tr("Fully charged")
        if (Battery.isPluggedIn) return Translation.tr("Plugged in")
        if (root.low) return Translation.tr("Low battery")
        return Translation.tr("On battery")
    }
    readonly property string statusIcon: {
        if (!Battery.available) return "battery_alert"
        if (Battery.isCharging) return "battery_charging_full"
        if (root.low) return "battery_alert"
        return Icons.getBatteryIcon(root.percent)
    }
    readonly property color statusColor: root.low ? Appearance.colors.colError : Impulse.accent

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Impulse.cardInset
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            spacing: Impulse.iconGap

            MaterialSymbol {
                text: root.statusIcon
                iconSize: 18
                color: root.low ? root.statusColor : Impulse.muted
                Layout.alignment: Qt.AlignVCenter
            }

            ImpulseText {
                text: Translation.tr("Battery")
                color: Impulse.muted
                font.pixelSize: 11
                font.letterSpacing: 0.6
                weight: 650
                Layout.fillWidth: true
            }

            ImpulseText {
                text: root.statusText
                color: root.low ? root.statusColor : Impulse.muted
                font.pixelSize: 12
                weight: 560
                horizontalAlignment: Text.AlignRight
                Layout.maximumWidth: 100
            }
        }

        ImpulseText {
            Layout.fillWidth: true
            Layout.fillHeight: true
            text: Battery.available ? root.percent + "%" : "--%"
            color: root.low ? root.statusColor : Impulse.ink
            font.pixelSize: 34
            font.features: ({ "tnum": 1 })
            weight: 650
            verticalAlignment: Text.AlignVCenter
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 5
            radius: height / 2
            color: Impulse.field
            opacity: Battery.available ? 1 : 0.55

            Rectangle {
                width: parent.width * root.level
                height: parent.height
                radius: parent.radius
                color: root.low ? Appearance.colors.colError : Impulse.accent
            }
        }
    }
}
