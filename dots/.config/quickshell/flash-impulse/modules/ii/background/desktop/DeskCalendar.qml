pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import qs.services
import "../../sidebarRight/calendar/calendar_layout.js" as CalendarLayout

// Month view for the desktop grid. The host paints the surface; this item only
// owns its content and keeps month navigation state to itself.
DeskSurface {
    id: root

    // Same locale resolution as the sidebar calendar so both agree on month
    // names, weekday order and the first day of the week.
    readonly property var locale: {
        const name = Config.options.calendar.locale.trim().replace(/-/g, "_");
        const requested = Qt.locale(name || Translation.languageCode);
        return requested.name === "C" ? Qt.locale() : requested;
    }
    readonly property int weekStart: [root.locale.firstDayOfWeek % 7, 1, 0, 6][settings.firstDay]
    readonly property bool showSummary: settings.summary !== 2 && width >= 435 && (settings.summary === 1 || width >= 2.05 * height)
    // Local noon stays on the same date across daylight saving changes.
    readonly property string currentDay: Qt.formatDate(DateTime.clock.date, "yyyy-MM-dd")
    readonly property date today: new Date(currentDay + "T12:00:00")

    QtObject {
        id: state
        property int monthShift: 0
    }

    readonly property date viewingDate: new Date(root.today.getFullYear(), root.today.getMonth() + state.monthShift, 1, 12)
    readonly property var calendarLayout: CalendarLayout.getCalendarLayout(root.viewingDate, root.today, root.weekStart)
    readonly property var cells: root.calendarLayout.reduce((all, week) => all.concat(week), [])
    readonly property string monthTitle: {
        const name = root.locale.standaloneMonthName(root.viewingDate.getMonth(), Locale.LongFormat);
        return `${name.charAt(0).toUpperCase()}${name.slice(1)} ${root.viewingDate.getFullYear()}`;
    }

    implicitWidth: 260
    implicitHeight: 230

    RowLayout {
        anchors.fill: parent
        anchors.margins: root.inset
        spacing: root.gap

        Item {
            id: todaySummary
            visible: root.showSummary
            Layout.fillHeight: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: root.showSummary ? Math.round((root.width - 2 * root.inset - root.gap) * 0.28) : 0

            DeskText {
                widget: root
                id: todayWeekday
                anchors { top: parent.top; left: parent.left; right: parent.right }
                text: {
                    const name = root.locale.toString(root.today, "dddd");
                    return name.charAt(0).toLocaleUpperCase() + name.slice(1);
                }
                font.pixelSize: root.captionSize
                weight: 600
                color: root.accent
            }
            DeskText {
                widget: root
                anchors {
                    top: todayWeekday.bottom
                    bottom: todayMonth.top
                    left: parent.left
                    right: parent.right
                }
                text: root.today.getDate()
                horizontalAlignment: Text.AlignLeft
                verticalAlignment: Text.AlignVCenter
                font.pixelSize: Math.max(16, Math.min(180, Math.round(height * 0.85)))
                fontSizeMode: Text.Fit
                minimumPixelSize: root.titleSize
                weight: 660
                color: root.ink
            }
            DeskText {
                widget: root
                id: todayMonth
                anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
                text: {
                    const name = root.locale.toString(root.today, "MMMM yyyy");
                    return name.charAt(0).toLocaleUpperCase() + name.slice(1);
                }
                font.pixelSize: root.bodySize
                color: root.muted
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: root.gap

            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: root.controlSize
                spacing: Impulse.tightGap

                ImpulseButton {
                    id: titleButton
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredHeight: root.controlSize
                    implicitHeight: root.controlSize
                    padding: 0
                    toggled: state.monthShift !== 0
                    colBackgroundHover: titleButton.toggled && !root.editing ? Impulse.surface : "transparent"
                    onClicked: if (!root.editing) state.monthShift = 0
                    Accessible.name: root.monthTitle
                    contentItem: DeskText {
                        widget: root
                        text: root.monthTitle
                        horizontalAlignment: Text.AlignLeft
                        font.pixelSize: root.titleSize
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: 12
                        weight: 620
                        color: titleButton.toggled ? root.accent : root.ink
                    }
                    StyledToolTip {
                        text: Translation.tr("Jump to current month")
                        extraVisibleCondition: titleButton.toggled && !root.editing
                    }
                }

                ImpulseButton {
                    id: previousButton
                    implicitWidth: root.controlSize
                    implicitHeight: root.controlSize
                    Layout.preferredWidth: root.controlSize
                    Layout.preferredHeight: root.controlSize
                    padding: 0
                    enabled: !root.editing
                    onClicked: state.monthShift--
                    Accessible.name: Translation.tr("Previous month")
                    contentItem: MaterialSymbol {
                        text: "chevron_left"
                        iconSize: Math.round(root.controlSize * 0.58)
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        color: root.ink
                    }
                    StyledToolTip { text: Translation.tr("Previous month") }
                }

                ImpulseButton {
                    id: nextButton
                    implicitWidth: root.controlSize
                    implicitHeight: root.controlSize
                    Layout.preferredWidth: root.controlSize
                    Layout.preferredHeight: root.controlSize
                    padding: 0
                    enabled: !root.editing
                    onClicked: state.monthShift++
                    Accessible.name: Translation.tr("Next month")
                    contentItem: MaterialSymbol {
                        text: "chevron_right"
                        iconSize: Math.round(root.controlSize * 0.58)
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        color: root.ink
                    }
                    StyledToolTip { text: Translation.tr("Next month") }
                }
            }

            Item {
                id: body
                Layout.fillWidth: true
                Layout.fillHeight: true

                readonly property real cellWidth: width / 7
                readonly property real cellHeight: height / (root.settings.weekdays ? 6.7 : 6)
                readonly property real cellSide: Math.max(4, Math.min(cellWidth, cellHeight))
                readonly property real weekdayHeight: root.settings.weekdays ? cellHeight * 0.7 : 0
                readonly property real dayFontSize: Math.max(9, Math.min(root.bodySize, cellSide * 0.54))
                readonly property real weekdayFontSize: Math.max(9, Math.min(root.captionSize, cellSide * 0.48))
                readonly property bool narrowWeekdays: cellWidth < weekdayFontSize * 3.1

                Column {
                    anchors.fill: parent
                    spacing: 0

                    Row {
                        width: parent.width
                        height: body.weekdayHeight
                        visible: root.settings.weekdays
                        Repeater {
                            model: 7
                            delegate: DeskText {
                                widget: root
                                required property int index
                                width: body.cellWidth
                                height: body.weekdayHeight
                                text: root.locale.standaloneDayName((root.weekStart + index) % 7,
                                    body.narrowWeekdays ? Locale.NarrowFormat : Locale.ShortFormat)
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                elide: Text.ElideNone
                                font.pixelSize: body.weekdayFontSize
                                color: root.muted
                            }
                        }
                    }

                    Grid {
                        width: parent.width
                        columns: 7
                        Repeater {
                            model: root.cells
                            delegate: Item {
                                id: dayCell
                                required property var modelData
                                readonly property bool isToday: modelData.today === 1
                                readonly property bool outside: modelData.offset !== 0
                                width: body.cellWidth
                                height: body.cellHeight
                                Accessible.name: root.locale.toString(modelData.date, "dddd, d MMMM yyyy")

                                Rectangle {
                                    anchors.centerIn: parent
                                    width: Math.round(Math.min(dayCell.width, dayCell.height) * 0.8)
                                    height: width
                                    radius: width / 2
                                    visible: dayCell.isToday
                                    color: root.highlight
                                }
                                DeskText {
                                    widget: root
                                    anchors.centerIn: parent
                                    visible: !dayCell.outside || root.settings.adjacent
                                    text: dayCell.modelData.day
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    font.pixelSize: body.dayFontSize
                                    font.features: ({ "tnum": 1 })
                                    weight: dayCell.isToday ? 650 : 500
                                    color: dayCell.isToday ? root.highlightInk
                                        : dayCell.outside ? Qt.alpha(root.muted, 0.64)
                                        : root.settings.weekends && [0, 6].includes(dayCell.modelData.date.getDay()) ? root.accent : root.ink
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
