pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.modules.common

// Keep the outgoing child mounted until its last frame. A second click
// reverses the transition from the current height.
Item {
    id: root
    required property bool shown
    property real gap: 0
    property real progress: shown ? 1 : 0
    default property alias content: holder.data
    Layout.fillWidth: true
    implicitHeight: Math.round(progress * (holder.implicitHeight + gap))
    visible: progress > 0
    enabled: shown
    opacity: Math.min(1, progress * 1.5)
    clip: progress < 1
    Behavior on progress { ImpulseMove { time: root.shown ? 300 : 185 } }

    Column {
        id: holder
        width: root.width
        y: root.gap - (1 - root.progress) * 12
    }
}
