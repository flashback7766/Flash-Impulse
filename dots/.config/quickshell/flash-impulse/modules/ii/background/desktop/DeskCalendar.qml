import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import qs.services
import "../../sidebarRight/calendar/calendar_layout.js" as CalendarLayout

// Month view for the desktop grid. The host paints the surface; this item only
// owns its content and keeps month navigation state to itself.
Item {
    id: root
    required property bool editing

    // Same locale resolution as the sidebar calendar so both agree on month
    // names, weekday order and the first day of the week.
    readonly property var locale: {
        const name = Config.options.calendar.locale.trim().replace(/-/g, "_");
        const requested = Qt.locale(name || Translation.languageCode);
        return requested.name === "C" ? Qt.locale() : requested;
    }
    readonly property int weekStart: root.locale.firstDayOfWeek % 7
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

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Impulse.cardInset
        spacing: Impulse.gap

        RowLayout {
            Layout.fillWidth: true
            spacing: Impulse.tightGap

            ImpulseButton {
                id: titleButton
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                implicitHeight: 30
                padding: 0
                toggled: state.monthShift !== 0
                colBackgroundHover: titleButton.toggled && !root.editing ? Impulse.surface : "transparent"
                onClicked: if (!root.editing) state.monthShift = 0
                Accessible.name: root.monthTitle
                contentItem: ImpulseText {
                    text: root.monthTitle
                    horizontalAlignment: Text.AlignLeft
                    font.pixelSize: 15
                    weight: 620
                    color: titleButton.toggled ? Impulse.accent : Impulse.ink
                }
                StyledToolTip {
                    text: Translation.tr("Jump to current month")
                    extraVisibleCondition: titleButton.toggled && !root.editing
                }
            }

            ImpulseButton {
                id: previousButton
                implicitWidth: 30
                implicitHeight: 30
                padding: 0
                enabled: !root.editing
                onClicked: state.monthShift--
                Accessible.name: Translation.tr("Previous month")
                contentItem: MaterialSymbol {
                    text: "chevron_left"
                    iconSize: 20
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    color: Impulse.ink
                }
                StyledToolTip { text: Translation.tr("Previous month") }
            }

            ImpulseButton {
                id: nextButton
                implicitWidth: 30
                implicitHeight: 30
                padding: 0
                enabled: !root.editing
                onClicked: state.monthShift++
                Accessible.name: Translation.tr("Next month")
                contentItem: MaterialSymbol {
                    text: "chevron_right"
                    iconSize: 20
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    color: Impulse.ink
                }
                StyledToolTip { text: Translation.tr("Next month") }
            }
        }

        Item {
            id: body
            Layout.fillWidth: true
            Layout.fillHeight: true

            // Weekday labels take 0.62 of a row, so the whole block scales as
            // one unit and the cells stay square at any widget size.
            readonly property real cellSide: Math.max(0, Math.floor(Math.min(width / 7, height / 6.62)))
            readonly property real weekdayHeight: Math.round(cellSide * 0.62)
            readonly property real dayFontSize: Math.max(10, Math.min(19, cellSide * 0.5))
            readonly property real weekdayFontSize: Math.max(9, Math.min(12, cellSide * 0.44))

            Column {
                anchors.centerIn: parent
                spacing: 0

                Row {
                    height: body.weekdayHeight
                    Repeater {
                        model: 7
                        delegate: ImpulseText {
                            required property int index
                            width: body.cellSide
                            height: body.weekdayHeight
                            text: root.locale.standaloneDayName((root.weekStart + index) % 7, Locale.ShortFormat)
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            elide: Text.ElideNone
                            font.pixelSize: body.weekdayFontSize
                            color: Impulse.muted
                        }
                    }
                }

                Grid {
                    columns: 7
                    Repeater {
                        model: root.cells
                        delegate: Item {
                            id: dayCell
                            required property var modelData
                            readonly property bool isToday: modelData.today === 1
                            readonly property bool outside: modelData.offset !== 0
                            width: body.cellSide
                            height: body.cellSide
                            Accessible.name: root.locale.toString(modelData.date, "dddd, d MMMM yyyy")

                            Rectangle {
                                anchors.centerIn: parent
                                width: Math.round(dayCell.width * 0.8)
                                height: width
                                radius: width / 2
                                visible: dayCell.isToday
                                color: Impulse.warm
                            }
                            ImpulseText {
                                anchors.centerIn: parent
                                text: dayCell.modelData.day
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                font.pixelSize: body.dayFontSize
                                font.features: ({ "tnum": 1 })
                                weight: dayCell.isToday ? 650 : 500
                                color: dayCell.isToday ? Impulse.warmInk
                                    : dayCell.outside ? Qt.alpha(Impulse.muted, 0.55) : Impulse.ink
                            }
                        }
                    }
                }
            }
        }
    }
}
