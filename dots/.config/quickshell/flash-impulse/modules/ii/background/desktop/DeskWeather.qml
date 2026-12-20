// Current conditions on the desktop. The Weather service refreshes itself on
// its own interval, so this tile only binds to Weather.data and never fetches.
import qs.modules.common
import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Layouts

Item {
    id: root

    // Set by the arrangement layer while the tile is being moved or resized.
    required property bool editing

    readonly property int padding: Impulse.cardInset

    // The service leaves lastRefresh at 0 until the first response lands, so it
    // is the only reliable "we have real numbers" signal.
    readonly property bool hasData: Boolean(Weather.data?.lastRefresh)
    readonly property string temperature: root.hasData ? (String(Weather.data?.temp ?? "") || "--°") : "--°"
    readonly property string city: typeof Weather.data?.city === "string" ? Weather.data.city : ""
    readonly property string condition: root.conditionLabel(Weather.data?.wCode)
    readonly property string iconName: root.hasData
        ? (Icons.getWeatherIcon(Weather.data?.wCode) ?? "cloud")
        : "cloud_off"

    readonly property string summary: {
        if (!root.hasData)
            return Translation.tr("Waiting for weather");
        return [root.condition, root.city].filter(part => part.length > 0).join(" · ");
    }

    readonly property string details: {
        if (!root.hasData)
            return "";
        const parts = [];
        if (Weather.data?.tempFeelsLike)
            parts.push(Translation.tr("Feels like %1").arg(Weather.data.tempFeelsLike));
        if (Weather.data?.humidity)
            parts.push(Translation.tr("Humidity %1").arg(Weather.data.humidity));
        return parts.join(" · ");
    }

    // MaterialSymbol mints a font engine per distinct size, so the glyph follows
    // the tile in 4px steps instead of continuously.
    readonly property int iconSize: {
        const ideal = Math.min(root.width, root.height) * 0.3;
        return Math.max(24, Math.min(48, 24 + 4 * Math.round((ideal - 24) / 4)));
    }

    // The service exposes icon names only; deriving the label from them keeps a
    // single source of truth for the code-to-condition mapping.
    function conditionLabel(code) {
        switch (Icons.getWeatherIcon(code)) {
        case "clear_day":
            return Translation.tr("Clear");
        case "partly_cloudy_day":
            return Translation.tr("Partly cloudy");
        case "cloud":
            return Translation.tr("Cloudy");
        case "foggy":
            return Translation.tr("Fog");
        case "rainy":
            return Translation.tr("Rain");
        case "weather_hail":
            return Translation.tr("Hail");
        case "thunderstorm":
            return Translation.tr("Thunderstorm");
        case "snowing":
            return Translation.tr("Snow");
        case "snowing_heavy":
            return Translation.tr("Heavy snow");
        case "cloudy_snowing":
            return Translation.tr("Snow showers");
        }
        return "";
    }

    implicitWidth: 220
    implicitHeight: 110

    Item {
        anchors.fill: parent

        RowLayout {
            anchors.fill: parent
            anchors.margins: root.padding
            spacing: Impulse.groupGap

            Rectangle {
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: root.iconSize + 16
                Layout.preferredHeight: root.iconSize + 16
                radius: Impulse.controlRadius
                color: root.hasData ? Impulse.warmTint : Impulse.field
                Behavior on color { ColorAnimation { duration: Impulse.ms(145) } }

                MaterialSymbol {
                    anchors.centerIn: parent
                    iconSize: root.iconSize
                    fill: 0
                    text: root.iconName
                    color: root.hasData ? Impulse.accent : Impulse.muted
                }
            }

            ColumnLayout {
                Layout.alignment: Qt.AlignVCenter
                Layout.fillWidth: true
                spacing: Impulse.textGap

                ImpulseText {
                    Layout.fillWidth: true
                    text: root.temperature
                    color: root.hasData ? Impulse.ink : Impulse.muted
                    font.pixelSize: Appearance.font.pixelSize.huge
                    weight: 620
                }

                ImpulseText {
                    Layout.fillWidth: true
                    text: root.summary
                    color: Impulse.muted
                    font.pixelSize: Appearance.font.pixelSize.smallie
                }

                ImpulseText {
                    Layout.fillWidth: true
                    visible: text.length > 0
                    text: root.details
                    color: Impulse.muted
                    font.pixelSize: Appearance.font.pixelSize.smaller
                }
            }
        }
    }
}
