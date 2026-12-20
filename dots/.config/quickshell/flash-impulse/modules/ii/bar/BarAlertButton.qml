pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import qs.services

RippleButton {
    readonly property int unreadCount: Notifications.unread
    property int previousCount: 0
    property bool ready: false
    Component.onCompleted: ready = true
    onUnreadCountChanged: {
        if (ready && unreadCount > previousCount && !Notifications.silent && visible && Impulse.motion) ring.restart()
        previousCount = unreadCount
    }
    onHoveredChanged: if (hovered && Impulse.motion) ring.restart()
    implicitWidth: bellRow.implicitWidth + 8
    implicitHeight: 32
    buttonRadius: 16
    onClicked: GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen
    Row {
        id: bellRow
        anchors.centerIn: parent
        spacing: 5
        MaterialSymbol {
            transformOrigin: Item.Top
            SequentialAnimation on rotation {
                id: ring
                running: false
                ImpulseMove { to: 17; time: 85 }
                ImpulseMove { to: -13; time: 120; easing.type: Easing.InOutSine }
                ImpulseMove { to: 7; time: 105; easing.type: Easing.InOutSine }
                ImpulseMove { to: 0; time: 135 }
            }
            text: Notifications.silent ? "notifications_paused" : "notifications"
            color: Impulse.ink
            fill: Notifications.unread > 0 ? 1 : 0
            iconSize: 19
        }
        ImpulseText {
            roll: true
            visible: Notifications.unread > 0
            text: Notifications.unread
            weight: 640
            font.pixelSize: 13
            anchors.verticalCenter: parent.verticalCenter
        }
    }
}
