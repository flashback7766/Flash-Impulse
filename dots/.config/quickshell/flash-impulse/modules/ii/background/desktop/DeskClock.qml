pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.modules.common
import qs.modules.common.widgets
import qs.services
import "layout.js" as Layout

DeskSurface {
    id: root
    implicitWidth: 240
    implicitHeight: 112
    property bool minuteOnly: false
    property bool tickSeconds: true
    property real contour: 0

    readonly property var locale: Qt.locale(Config.options.calendar.locale.trim().replace(/-/g, "_") || Translation.languageCode)
    readonly property bool customTime: settings.timeMode === 3
    readonly property string basePattern: customTime ? (settings.timePattern || "hh:mm")
        : ["", "HH:mm", "h:mm AP"][settings.timeMode] || Config.options.time.format || "hh:mm"
    readonly property string pattern: {
        if (minuteOnly) return Layout.minutePattern(basePattern)
        if (customTime || !settings.seconds || Layout.hasSeconds(basePattern)) return basePattern
        return basePattern.replace(/m+/, "$&:ss")
    }
    // Request seconds only for a widget that is actually displaying them.
    Loader {
        id: secondClock
        active: root.visible && root.tickSeconds && !root.minuteOnly && Layout.hasSeconds(root.pattern)
            && DateTime.clock.precision !== SystemClock.Seconds
        sourceComponent: SystemClock { precision: SystemClock.Seconds }
    }
    readonly property date now: secondClock.item?.date ?? DateTime.clock.date
    readonly property string digits: Qt.locale().toString(now, pattern)
    // Only construct markup for known numeric formats. Custom text stays plain.
    readonly property var parts: /^(\d{1,2}):(\d{2})(:\d{2})?(\s?[AaPp][Mm])?$/.exec(digits)
    readonly property bool split: Layout.clockSplit(settings, width, height)
    readonly property bool stacked: !!parts && (settings.arrangement === 1 || !settings.arrangement && tall)
    readonly property string suffix: parts ? (parts[3] || "") + (parts[4] || "") : ""
    readonly property bool week: Layout.clockWeek(settings, width, height)
    readonly property date today: DateTime.clock.date
    readonly property int first: (today.getDay() - locale.firstDayOfWeek + 7) % 7
    readonly property string weekday: {
        const label = locale.toString(today, "dddd")
        return label.charAt(0).toLocaleUpperCase() + label.slice(1)
    }
    readonly property string dateLabel: {
        switch (settings.dateMode) {
        case 1: return Qt.formatDate(today, locale.dateFormat(Locale.ShortFormat))
        case 2: return weekday
        case 3: return locale.toString(today, settings.datePattern || "ddd, d MMM")
        case 4: return ""
        }
        const month = locale.toString(today, locale.name === "en_US" ? "MMMM d" : "d MMMM")
        return split ? month : weekday + "  ·  " + month
    }
    readonly property int dateSize: Math.round(Math.min(30, Math.max(14, unit * 0.115)) * settings.dateSize / 100)
    readonly property int alignment: settings.align ? textAlign : Text.AlignHCenter

    // This face moves between the desktop and the larger AOD dial.
    // Keep the glyph outlines, not a native-size bitmap, through the transform.
    readonly property int glyphRenderer: GraphicsInfo.api === GraphicsInfo.Software ? Text.NativeRendering : Text.CurveRendering
    component ClockDate: DeskText {
        widget: root
        renderType: root.glyphRenderer
        font.hintingPreference: Font.PreferNoHinting
        outlineStrength: root.contour
        familyOverride: root.settings.dateFont || root.settings.font
        width: dateLine.width
        horizontalAlignment: root.split && !root.settings.align ? Text.AlignRight : root.alignment
        fontSizeMode: Text.HorizontalFit
        minimumPixelSize: 10
    }

    Item {
        anchors.fill: parent
        anchors.margins: root.inset
        DeskText {
            id: time
            widget: root
            renderType: root.glyphRenderer
            font.hintingPreference: Font.PreferNoHinting
            outlineStrength: root.contour
            width: root.split ? Math.round(parent.width * 0.59) : parent.width
            height: parent.height - weekStrip.height - (root.split ? 0 : dateLine.height) - subTime.height
            horizontalAlignment: root.split && !root.settings.align ? Text.AlignLeft : root.alignment
            textFormat: root.parts ? Text.StyledText : Text.PlainText
            text: {
                if (!root.parts) return root.digits
                const [, hours, minutes] = root.parts
                const accent = "<font color='" + (root.settings.highlight ? root.accent : root.ink) + "'>"
                return hours + (root.stacked ? "<br>" + accent + minutes + "</font>"
                                             : accent + ":</font>" + minutes + root.suffix)
            }
            font.pixelSize: Math.max(16, Math.min(320, Math.round(Math.min(
                height * (root.stacked ? 0.45 : 0.96),
                width * (root.stacked ? 0.68 : 0.34)) * root.textScale)))
            fontSizeMode: Text.Fit
            minimumPixelSize: 14
            font.features: ({ "tnum": 1 })
            weight: 680
        }

        DeskText {
            id: subTime
            widget: root
            renderType: root.glyphRenderer
            font.hintingPreference: Font.PreferNoHinting
            outlineStrength: root.contour
            visible: root.stacked && !!root.suffix
            text: root.suffix.trim()
            width: time.width
            height: visible ? root.titleSize * 1.5 : 0
            y: time.height
            horizontalAlignment: root.alignment
            font.features: ({ "tnum": 1 })
            font.pixelSize: root.titleSize
            color: root.muted
        }

        Column {
            id: dateLine
            anchors.right: parent.right
            y: root.split ? Math.round((parent.height - height) / 2) : time.height + subTime.height
            width: root.split ? parent.width - time.width - root.gap : parent.width
            ClockDate {
                visible: root.split && root.settings.dateMode === 0
                text: root.weekday
                color: root.accent
                font.pixelSize: root.titleSize
            }
            ClockDate {
                visible: !!text
                text: root.dateLabel
                height: Math.ceil(root.dateSize * 1.45)
                font.pixelSize: root.dateSize
                weight: root.split ? 640 : 560
            }
        }

        Row {
            id: weekStrip
            anchors.bottom: parent.bottom
            width: parent.width
            height: root.week ? root.gap + root.captionSize * 4 : 0
            visible: root.week
            Repeater {
                model: root.week ? 7 : 0
                delegate: Item {
                    id: day
                    required property int index
                    readonly property bool current: index === root.first
                    readonly property date date: new Date(root.today.getFullYear(), root.today.getMonth(), root.today.getDate() + index - root.first, 12)
                    width: weekStrip.width / 7
                    height: weekStrip.height
                    DeskText {
                        widget: root
                        familyOverride: root.settings.dateFont || root.settings.font
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: root.gap
                        text: root.locale.standaloneDayName(day.date.getDay(), Locale.NarrowFormat)
                        font.pixelSize: root.captionSize
                        color: day.current ? root.accent : root.muted
                    }
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        width: Math.min(parent.width - 2, root.captionSize * 2)
                        height: width
                        radius: width / 2
                        color: day.current ? root.highlight : "transparent"
                        DeskText {
                            widget: root
                            familyOverride: root.settings.dateFont || root.settings.font
                            anchors.centerIn: parent
                            text: day.date.getDate()
                            weight: day.current ? 700 : 540
                            font.pixelSize: root.captionSize
                            color: day.current ? root.highlightInk : root.ink
                        }
                    }
                }
            }
        }
    }
}
