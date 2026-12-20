pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import qs.services

ImpulseButton {
    implicitWidth: bellRow.implicitWidth + 8
    implicitHeight: 32
    onClicked: GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen
    Row {
        id: bellRow
        anchors.centerIn: parent
        spacing: 5
        MaterialSymbol {
            text: Notifications.silent ? "notifications_paused" : "notifications"
            color: Notifications.unread > 0 ? Impulse.accent : Impulse.ink
            Behavior on color { ColorAnimation { duration: Impulse.ms(165) } }
            fill: Notifications.unread > 0 ? 1 : 0
            iconSize: 19
        }
        ImpulseText {
            visible: Config.options.bar.indicators.notifications.showUnreadCount && Notifications.unread > 0
            text: Notifications.unread
            weight: 640
            font.pixelSize: 13
            anchors.verticalCenter: parent.verticalCenter
        }
    }
}
