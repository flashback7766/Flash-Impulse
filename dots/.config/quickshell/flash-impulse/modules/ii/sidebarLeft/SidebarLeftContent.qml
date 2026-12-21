import qs.modules.common
import QtQuick
import Quickshell.Widgets

Item {
    id: root
    required property var scopeRoot
    property int sidebarPadding: Impulse.gap
    anchors.fill: parent

    // Forwarded for SidebarLeft's unload check — see its contentBusy.
    readonly property bool composerBusy: aiChat.composerBusy
    function manageProviders() { aiChat.manageProviders() }

    // Quickshell's own rounded-clipping rectangle rather than the layer.effect
    // OpacityMask this replaces: same rounded corners, without rendering the
    // whole panel through an offscreen buffer to get them.
    ClippingRectangle {
        anchors {
            fill: parent
            margins: root.sidebarPadding
        }
        radius: Impulse.cardRadius
        color: Impulse.base

        AiChat {
            id: aiChat
            anchors.fill: parent
        }
    }
}
