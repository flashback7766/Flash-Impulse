import QtQuick
import qs
import qs.modules.common
import qs.modules.common.widgets
import qs.services

MouseArea {
    id: clock
    required property bool showDate
    property int duplicate: 0
    readonly property bool dateShown: showDate && (duplicate & 2) === 0
    readonly property bool timeShown: (duplicate & 1) === 0
    readonly property bool active: dateShown || timeShown
    property real dateReveal: dateShown ? 1 : 0
    property real timeReveal: timeShown ? 1 : 0
    property real shownReveal: active ? 1 : 0
    Behavior on dateReveal { ImpulseMove { time: 205 } }
    Behavior on timeReveal { ImpulseMove { time: 205 } }
    Behavior on shownReveal { ImpulseMove { time: 205 } }

    readonly property real fullWidth: timeText.implicitWidth + 6 + (showDate ? dateText.implicitWidth + 10 : 0)
    implicitWidth: content.implicitWidth + 6 * shownReveal
    implicitHeight: 34
    enabled: active
    hoverEnabled: active && !Config.options.bar.tooltips.clickToShow
    onClicked: if (!Config.options.bar.tooltips.clickToShow) GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen

    Item {
        id: content
        anchors.centerIn: parent
        readonly property real topPart: Math.max(dateText.baselineOffset, timeText.baselineOffset)
        readonly property real bottomPart: Math.max(dateText.implicitHeight - dateText.baselineOffset, timeText.implicitHeight - timeText.baselineOffset)
        // Share one line box even while a label is fading or fully hidden.
        readonly property real textBaseline: (height + topPart - bottomPart) / 2
        readonly property real gap: 10 * Math.min(clock.dateReveal, clock.timeReveal)
        implicitWidth: dateSlot.width + gap + timeSlot.width
        width: implicitWidth
        height: clock.height

        Item {
            id: dateSlot
            anchors.left: parent.left
            width: dateText.implicitWidth * clock.dateReveal
            height: parent.height
            clip: true
            opacity: clock.dateReveal
            visible: clock.dateReveal > 0
            ImpulseText {
                id: dateText
                y: content.textBaseline - baselineOffset
                color: Impulse.muted
                text: Qt.locale(Translation.languageCode).toString(DateTime.clock.date, "ddd, d MMM")
                weight: 550
            }
        }
        Item {
            id: timeSlot
            anchors.right: parent.right
            width: timeText.implicitWidth * clock.timeReveal
            height: parent.height
            clip: true
            opacity: clock.timeReveal
            visible: clock.timeReveal > 0
            ImpulseText {
                id: timeText
                anchors.right: parent.right
                y: content.textBaseline - baselineOffset
                text: DateTime.time
                // Keep the same digit height, including the Cyrillic fallback.
                font.family: dateText.font.family
                font.pixelSize: dateText.font.pixelSize
                font.weight: dateText.cyrillic ? Font.Bold : Font.Normal
                weight: 680
                font.letterSpacing: 0.5
            }
        }
    }
    Item {
        anchors.fill: parent
        opacity: clock.shownReveal
        Rectangle {
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.topMargin: 5
            width: 5
            height: 5
            radius: 3
            color: Impulse.accent
            opacity: Config.options.bar.indicators.notifications.showUnreadCount && Notifications.unread > 0 ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Impulse.ms(160) } }
        }
    }
    ClockWidgetPopup { hoverTarget: clock }
}
