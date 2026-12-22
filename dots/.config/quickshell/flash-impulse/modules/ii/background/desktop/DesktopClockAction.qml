pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.modules.common
import qs.services

// Only desktop hosts install this target. The lock screen reuses the same
// clock face and must continue to wake on a tap anywhere on the dial.
ClockTap {
    id: root
    required property string output
    property real radius: Impulse.cardRadius
    enabled: !GlobalStates.desktopEditor && !GlobalStates.screenLocked
        && !GlobalStates.desktopSuspended && GlobalStates.desktopReveal === 1
    Accessible.name: Translation.tr("Lock screen") + " · " + Translation.tr("Always-on display")
    onActivated: GlobalStates.ambientLockRequested()
    onEditRequested: GlobalStates.desktopEditor = output

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: Impulse.accent
        opacity: root.down && !root.movable ? 0.09 : 0
        Behavior on opacity { NumberAnimation { duration: Impulse.ms(100); easing.type: Easing.OutCubic } }
    }
}
