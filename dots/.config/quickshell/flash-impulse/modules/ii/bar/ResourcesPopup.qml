pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.modules.common

StyledPopup {
    id: root
    // The tooltip can be opened by touch as well as by hovering a meter.
    displayTime: 5500
    fadeOnDismiss: true

    Loader {
        anchors.centerIn: parent
        active: root.active
        sourceComponent: ResourceDetails {
            readonly property var display: root.hoverTarget?.QsWindow.window?.screen ?? Quickshell.screens[0]
            availableWidth: (display?.width ?? 1280) - 2 * (Appearance.sizes.elevationMargin + Impulse.panelInset)
                - (Config.options.bar.vertical ? Appearance.sizes.verticalBarWidth : 0)
        }
    }
}
