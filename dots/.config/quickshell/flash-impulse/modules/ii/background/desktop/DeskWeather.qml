pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import qs.services

DeskSurface {
    id: root
    implicitWidth: 220
    implicitHeight: 110

    readonly property bool hasData: !!Weather.data?.lastRefresh
    readonly property string condition: root.conditionLabel(Weather.data?.wCode)
    readonly property string iconName: hasData ? Icons.getWeatherIcon(Weather.data?.wCode) ?? "cloud" : "cloud_off"
    readonly property bool stacked: height >= 220 && (settings.arrangement === 2 || !settings.arrangement && width < 1.18 * height)
    readonly property bool sideDetails: !stacked && width >= 440 && width > 2.65 * height && (settings.feels || settings.humidity || settings.wind)
    readonly property bool showDetails: hasData && (settings.feels || settings.humidity || settings.wind) && (sideDetails || height >= 164 && (width >= 266 || stacked))
    readonly property int detailHeight: showDetails && !sideDetails ? root.controlSize : 0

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

    component WeatherLine: DeskText {
        widget: root
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        fontSizeMode: Text.HorizontalFit
        horizontalAlignment: root.stacked ? Text.AlignHCenter : Text.AlignLeft
        minimumPixelSize: 11
        visible: !!text
    }

    component WeatherDetail: RowLayout {
        id: item
        required property string symbol
        required property string value
        required property string description
        visible: !!value
        spacing: Impulse.tightGap
        Layout.fillWidth: true
        MaterialSymbol {
            text: item.symbol
            iconSize: root.captionSize + 5
            color: root.accent
        }
        DeskText {
            widget: root
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            text: item.value
            Accessible.name: item.description
            font.pixelSize: root.captionSize
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 10
        }
    }

    Item {
        id: content
        anchors.fill: parent
        anchors.margins: root.inset
        Item {
            id: overview
            width: parent.width - (root.sideDetails && root.showDetails ? details.width + root.gap : 0)
            height: parent.height - root.detailHeight
            MaterialSymbol {
                id: sky
                property int span: Math.min(176, Math.floor(root.stacked
                    ? Math.min(parent.width * 0.7, parent.height * 0.38)
                    : Math.min(parent.width * (root.settings.condition && root.condition.length > 16 ? 0.24 : 0.36),
                               parent.height * 0.82)))
                iconSize: Math.max(16, Math.floor(span / 4) * 4)
                visible: root.settings.icon
                width: visible ? iconSize : 0
                height: width
                x: root.stacked ? Math.round((parent.width - width) / 2) : parent.width - width
                y: root.stacked ? 0 : Math.round((parent.height - height) / 2)
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: root.iconName
                fill: 1
                color: !root.hasData ? root.muted : (text === "clear_day" || text === "partly_cloudy_day")
                    ? root.accent : Impulse.blue
            }

            ColumnLayout {
                id: readings
                width: root.stacked ? parent.width : parent.width - sky.width - root.gap
                y: (root.stacked ? sky.height : 0) + Math.round((available - height) / 2)
                readonly property int available: parent.height - (root.stacked ? sky.height : 0)
                spacing: Impulse.textGap
                WeatherLine {
                    text: root.hasData ? (root.settings.city ? String(Weather.data?.city || "") : "") : Translation.tr("Weather")
                    font.pixelSize: root.titleSize
                    weight: 620
                }
                WeatherLine {
                    text: root.hasData ? String(Weather.data.temp ?? "") : ""
                    font.pixelSize: Math.max(24, Math.min(120, Math.floor((readings.available - (root.settings.city ? root.titleSize * 1.3 : 0) - (root.settings.condition ? root.bodySize * 1.3 : 0) - 4) * 0.78 * Math.min(root.fitScale, 1))))
                    weight: 680
                }
                WeatherLine {
                    text: root.hasData ? (root.settings.condition ? root.condition : "") : Translation.tr("Waiting for weather")
                    Layout.preferredWidth: 0
                    font.pixelSize: root.bodySize
                    color: root.muted
                }
            }
        }

        GridLayout {
            id: details
            visible: root.showDetails
            columns: root.sideDetails ? 1 : 3
            columnSpacing: root.gap
            rowSpacing: root.gap
            width: root.sideDetails ? Math.round(parent.width * 0.32) : parent.width
            height: root.sideDetails ? parent.height : root.detailHeight
            x: parent.width - width
            y: parent.height - height
            WeatherDetail {
                symbol: "device_thermostat"
                value: root.hasData && root.settings.feels ? String(Weather.data.tempFeelsLike ?? "") : ""
                description: Translation.tr("Feels like %1").arg(value)
            }
            WeatherDetail {
                symbol: "water_drop"
                value: root.hasData && root.settings.humidity ? String(Weather.data.humidity ?? "") : ""
                description: Translation.tr("Humidity %1").arg(value)
            }
            WeatherDetail {
                symbol: "air"
                value: root.hasData && root.settings.wind ? String(Weather.data.wind ?? "") : ""
                description: Translation.tr("Wind %1").arg(value)
            }
        }
    }
}
