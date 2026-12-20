pragma ComponentBehavior: Bound
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root
    required property real value
    required property string icon
    required property string name
    property bool rotateIcon: false
    property bool scaleIcon: false
    property bool muted: false
    property real from: 0
    property real to: 1
    readonly property real level: Number.isFinite(value) ? Math.max(0, value) : 0
    readonly property real fraction: Math.max(0, Math.min(1, (level - from) / Math.max(0.001, to - from)))
    property real displayFraction: fraction
    Behavior on displayFraction { ImpulseMove { time: 130 } }
    implicitHeight: 64
    implicitWidth: Appearance.sizes.osdWidth + 28
    color: Impulse.base
    border.color: Impulse.line
    radius: Impulse.panelRadius
    Accessible.role: Accessible.ProgressBar
    Accessible.name: root.name + " " + percent.text

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Impulse.panelInset
        anchors.rightMargin: Impulse.panelInset
        spacing: Impulse.groupGap
        MaterialSymbol {
            Layout.preferredWidth: 28
            horizontalAlignment: Text.AlignHCenter
            text: root.icon
            iconSize: 24
            color: root.muted ? Impulse.muted : Impulse.accent
            scale: root.scaleIcon ? 0.86 + root.displayFraction * 0.19 : 1
            rotation: root.rotateIcon ? 90 * root.displayFraction : 0
        }
        ColumnLayout {
            spacing: Impulse.gap
            RowLayout {
                spacing: Impulse.iconGap
                ImpulseText { Layout.fillWidth: true; Layout.minimumWidth: 0; text: root.name }
                ImpulseText {
                    id: percent
                    weight: 660
                    font.features: ({ "tnum": 1 })
                    text: Math.round(root.level * 100) + "%"
                    color: root.muted ? Impulse.muted : root.level > root.to ? Impulse.accent : Impulse.ink
                }
            }
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 5
                radius: 3
                color: Impulse.field
                Rectangle {
                    width: parent.width * root.displayFraction
                    height: parent.height
                    radius: parent.radius
                    color: root.muted ? Impulse.muted : Impulse.accent
                    opacity: root.muted ? 0.55 : 1
                    Behavior on opacity { ImpulseMove { time: 125 } }
                }
            }
        }
    }
}
