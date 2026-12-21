pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.common.widgets

ImpulseButton {
    id: root
    required property string label
    property string symbol: ""
    property bool primary: false
    property bool danger: false
    readonly property color ink: !enabled ? Impulse.muted : danger ? Impulse.danger
        : primary ? Impulse.warmInk : toggled ? Impulse.accent : Impulse.ink
    padding: 0
    implicitWidth: Math.ceil(content.implicitWidth) + 2 * Impulse.cardInset
    implicitHeight: Impulse.rowHeight
    Accessible.name: label
    colBackground: flat ? "transparent" : danger ? Qt.alpha(Impulse.danger, 0.12)
        : primary && enabled ? Impulse.warm : Impulse.surface
    colBackgroundHover: primary ? Qt.lighter(Impulse.warm, 1.1)
        : danger ? Qt.alpha(Impulse.danger, 0.18) : Impulse.raised
    contentItem: Item {
        RowLayout {
            id: content
            anchors.centerIn: parent
            width: Math.max(0, Math.min(Math.ceil(implicitWidth) + 2, parent.width - 2 * Impulse.iconGap))
            spacing: Impulse.iconGap
            MaterialSymbol {
                visible: !!root.symbol
                text: root.symbol
                iconSize: 17
                color: root.ink
                animateChange: true
                Behavior on color { ColorAnimation { duration: Impulse.ms(125) } }
            }
            ImpulseText {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                font.pixelSize: 13
                weight: 640
                color: root.ink
                text: root.label
                animateChange: true
            }
        }
    }
}
