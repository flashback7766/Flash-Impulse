pragma ComponentBehavior: Bound
import QtQuick
import qs.modules.common
import qs.modules.common.widgets
import qs.services

// Fixed slots keep neighbouring meters still across unit and interface changes.
Row {
    id: root
    property bool both: false
    property bool compact: false
    readonly property var sample: ResourceUsage.networkSample
    spacing: compact ? 3 : 5
    height: 20
    Accessible.name: ResourceUsage.networkLabel + " " + Translation.tr("↓ Receive") + " "
        + ResourceUsage.rate(sample?.down) + " " + Translation.tr("↑ Send") + " " + ResourceUsage.rate(sample?.up)

    ImpulseText {
        anchors.verticalCenter: parent.verticalCenter
        width: root.compact ? 26 : 30
        text: ResourceUsage.networkLabel
        color: Impulse.muted
        font.pixelSize: root.compact ? 11 : 12
        font.letterSpacing: 0.32
        weight: 650
    }
    component Speed: ImpulseText {
        required property bool incoming
        anchors.verticalCenter: parent.verticalCenter
        font.pixelSize: root.compact ? 12 : 13
        font.features: ({ "tnum": 1 })
        weight: 650
        width: root.compact ? 74 : 84
        readonly property var speed: incoming ? root.sample?.down : root.sample?.up
        text: speed === undefined ? "—" : (incoming ? "↓" : "↑") + ResourceUsage.rate(speed)
    }
    Speed { incoming: true }
    Speed { incoming: false; visible: root.both }
}
