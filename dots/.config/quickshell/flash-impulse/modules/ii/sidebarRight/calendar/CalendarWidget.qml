import qs.services
import qs.modules.common
import qs.modules.common.widgets
import "calendar_layout.js" as CalendarLayout
import QtQuick
import QtQuick.Layouts

Item {
    id: calendar
    readonly property var locale: {
        const name = Config.options.calendar.locale.trim().replace(/-/g, "_")
        const requested = Qt.locale(name || Translation.languageCode)
        return requested.name === "C" ? Qt.locale(Translation.languageCode) : requested
    }
    readonly property int weekStart: locale.firstDayOfWeek % 7
    // Local noon stays on the same date across daylight saving changes.
    readonly property date today: new Date(DateTime.clock.date.getFullYear(),
        DateTime.clock.date.getMonth(), DateTime.clock.date.getDate(), 12)
    property string selectedDay: ""
    anchors.topMargin: 10
    property int monthShift: 0
    readonly property date viewingDate: new Date(today.getFullYear(), today.getMonth() + monthShift, 1, 12)
    property var calendarLayout: CalendarLayout.getCalendarLayout(viewingDate, today, weekStart)
    width: calendarColumn.width
    implicitHeight: calendarColumn.height + 10 * 2

    Keys.onPressed: (event) => {
        if ((event.key === Qt.Key_PageDown || event.key === Qt.Key_PageUp)
            && event.modifiers === Qt.NoModifier) {
            if (event.key === Qt.Key_PageDown) {
                monthShift++;
            } else if (event.key === Qt.Key_PageUp) {
                monthShift--;
            }
            event.accepted = true;
        }
    }
    WheelSteps {
        id: monthWheel
        onStepped: direction => calendar.monthShift += direction
    }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        onWheel: event => monthWheel.scroll(event)
    }

    ColumnLayout {
        id: calendarColumn
        anchors.centerIn: parent
        spacing: Impulse.iconGap

        // Calendar header
        RowLayout {
            Layout.fillWidth: true
            spacing: Impulse.iconGap
            CalendarHeaderButton {
                clip: true
                readonly property string monthName: {
                    const month = calendar.locale.standaloneMonthName(viewingDate.getMonth())
                    return month.charAt(0).toUpperCase() + month.slice(1)
                }
                buttonText: `${monthShift != 0 ? "• " : ""}${monthName + " " + viewingDate.getFullYear()}`
                tooltipText: (monthShift === 0) ? "" : Translation.tr("Jump to current month")
                onClicked: {
                    monthShift = 0; calendar.selectedDay = "";
                }
            }
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: false
            }
            CalendarHeaderButton {
                forceCircle: true
                onClicked: {
                    monthShift--;
                }
                contentItem: MaterialSymbol {
                    text: "chevron_left"
                    iconSize: Appearance.font.pixelSize.larger
                    horizontalAlignment: Text.AlignHCenter
                    color: Appearance.colors.colOnLayer1
                }
            }
            CalendarHeaderButton {
                forceCircle: true
                onClicked: {
                    monthShift++;
                }
                contentItem: MaterialSymbol {
                    text: "chevron_right"
                    iconSize: Appearance.font.pixelSize.larger
                    horizontalAlignment: Text.AlignHCenter
                    color: Appearance.colors.colOnLayer1
                }
            }
        }

        // Week days row
        RowLayout {
            id: weekDaysRow
            Layout.alignment: Qt.AlignHCenter
            Layout.fillHeight: false
            spacing: Impulse.iconGap
            Repeater {
                model: 7
                delegate: CalendarDayButton {
                    day: calendar.locale.standaloneDayName((calendar.weekStart + index) % 7, Locale.ShortFormat)
                    isToday: 0
                    bold: true
                    enabled: false
                }
            }
        }

        // Real week rows
        Repeater {
            id: calendarRows
            model: 6
            delegate: RowLayout {
                Layout.alignment: Qt.AlignHCenter
                Layout.fillHeight: false
                spacing: Impulse.iconGap
                Repeater {
                    model: Array(7).fill(modelData)
                    delegate: CalendarDayButton {
                        readonly property var cell: calendar.calendarLayout[modelData][index]
                        day: cell.day
                        isToday: cell.today
                        Accessible.name: calendar.locale.toString(cell.date, "dddd, d MMMM yyyy")
                        highlighted: calendar.selectedDay === cell.date.toDateString()
                        onClicked: {
                            calendar.selectedDay = highlighted ? "" : cell.date.toDateString()
                            calendar.monthShift += cell.offset
                        }
                        StyledToolTip { text: calendar.locale.toString(parent.cell.date, "dddd, d MMMM yyyy") }
                    }
                }
            }
        }
    }
}
