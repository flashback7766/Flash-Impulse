import QtQuick
import QtQuick.Controls
import qs.modules.common

ScrollBar {
    id: root
    policy: ScrollBar.AsNeeded
    hoverEnabled: true
    padding: 0
    topPadding: vertical ? Math.min(8, height / 8) : 0
    bottomPadding: topPadding
    minimumSize: Math.min(1, 24 / Math.max(1, vertical ? availableHeight : availableWidth))
    contentItem: Item {
        implicitWidth: 10
        implicitHeight: 10
        Rectangle {
            property real thickness: root.pressed ? 6 : root.hovered ? 5 : 3
            anchors.centerIn: parent
            width: root.vertical ? thickness : parent.width
            height: root.vertical ? parent.height : thickness
            radius: thickness / 2
            color: root.pressed ? Impulse.accent : Impulse.muted
            opacity: root.pressed ? 1 : root.hovered ? 0.86 :
                root.active || root.policy === ScrollBar.AlwaysOn ? 0.58 : 0
            Behavior on thickness { ImpulseMove { time: 145 } }
            Behavior on opacity { ImpulseMove { time: root.active || root.hovered ? 95 : 260 } }
            Behavior on color { ColorAnimation { duration: Impulse.ms(120) } }
        }
    }
}
