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
    opacity: Impulse.phase(progress, 0, 0.8)
    clip: progress < 1
    Behavior on progress {
        enabled: Impulse.motion
        SmoothedAnimation {
            velocity: 1000 / Math.max(1, Impulse.ms(root.shown ? 310 : 220))
            reversingMode: SmoothedAnimation.Immediate
        }
    }

    Column {
        id: holder
        width: root.width
        y: root.gap - (1 - root.progress) * 10
    }
}
