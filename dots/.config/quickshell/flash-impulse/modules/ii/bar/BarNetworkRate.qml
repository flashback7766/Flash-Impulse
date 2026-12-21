pragma ComponentBehavior: Bound
import QtQuick
import qs.modules.common
import qs.modules.common.widgets
import qs.services

// Fixed slots keep neighbouring meters still across unit and interface changes.
Row {
    id: root
    property bool compact: false
    readonly property var sample: ResourceUsage.networkSample
    spacing: Impulse.iconGap
    height: 20
    Accessible.name: ResourceUsage.networkLabel + " " + Translation.tr("↓ Receive") + " "
        + ResourceUsage.rate(sample?.down) + " " + Translation.tr("↑ Send") + " " + ResourceUsage.rate(sample?.up)

    ImpulseTrackText {
        anchors.verticalCenter: parent.verticalCenter
        width: root.compact ? 26 : 30
        text: ResourceUsage.networkLabel
        color: Impulse.muted
        size: root.compact ? 11 : 12
        distance: 4
        duration: 180
        weight: 650
    }
    ImpulseTrackText {
        anchors.verticalCenter: parent.verticalCenter
        size: 12
        numeric: true
        distance: 4
        duration: 185
        weight: 650
        width: 80
        readonly property var speed: root.sample?.down
        text: speed === undefined ? "—" : "↓ " + ResourceUsage.rate(speed)
    }
}
