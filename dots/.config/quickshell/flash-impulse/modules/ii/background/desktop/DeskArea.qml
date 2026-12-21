import QtQuick
import qs.modules.common

// The editor and the lock screen use exactly the same usable rectangle.
Item {
    readonly property bool vertical: Config.options.bar.vertical
    readonly property int bar: vertical ? Appearance.sizes.verticalBarWidth : Appearance.sizes.barHeight
    anchors.fill: parent
    anchors.margins: Impulse.panelInset
    anchors.topMargin: Impulse.panelInset + (!vertical && !Config.options.bar.bottom ? bar : 0)
    anchors.bottomMargin: Impulse.panelInset + (!vertical && Config.options.bar.bottom ? bar : 0)
    anchors.leftMargin: Impulse.panelInset + (vertical && !Config.options.bar.bottom ? bar : 0)
    anchors.rightMargin: Impulse.panelInset + (vertical && Config.options.bar.bottom ? bar : 0)
}
