import QtQuick
import QtQuick.Layouts
import qs
import qs.modules.common
import qs.modules.common.widgets
import qs.services

MouseArea {
    id: clock
    required property bool showDate
    implicitWidth: date.implicitWidth + 6
    implicitHeight: 34
    hoverEnabled: !Config.options.bar.tooltips.clickToShow
    onClicked: if (!Config.options.bar.tooltips.clickToShow) GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen
    RowLayout {
        id: date
        anchors.centerIn: parent
        spacing: 10
        ImpulseText {
            Layout.alignment: Qt.AlignBaseline
            visible: clock.showDate
            color: Impulse.muted
            text: Qt.locale(Translation.languageCode).toString(DateTime.clock.date, "ddd, d MMM")
            weight: 550
        }
        ImpulseText {
            Layout.alignment: Qt.AlignBaseline
            // Align the larger digits with the date without moving the date.
            transform: Translate { y: clock.showDate ? 2 : 0 }
            text: DateTime.time
            font.pixelSize: 16
            weight: 680
            font.letterSpacing: 0.35
        }
    }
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
    ClockWidgetPopup { hoverTarget: clock }
}
