import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland

LazyLoader {
    id: root

    property Item hoverTarget
    default property Item contentItem
    property real popupBackgroundMargin: 0

    property Timer clickTimeout: Timer { interval: 1750 }
    property Connections clickFeedback: Connections {
        target: root.hoverTarget
        enabled: Config.options.bar.tooltips.clickToShow
        function onClicked() { root.clickTimeout.restart() }
    }
    // Crossing neighboring icons should not create a stream of surfaces.
    readonly property bool hovering: !!hoverTarget?.visible && !Config.options.bar.tooltips.clickToShow
        && (hoverTarget.containsMouse ?? hoverTarget.hovered ?? false)
    property Timer hoverDelay: Timer {
        interval: 275
        running: root.hovering
        onTriggered: root.hoverReady = true
    }
    property bool hoverReady: false
    onHoveringChanged: if (!hovering) hoverReady = false
    active: !!hoverTarget?.visible && (Config.options.bar.tooltips.clickToShow ? clickTimeout.running : hoverReady)

    component: PanelWindow {
        id: popupWindow
        color: "transparent"
        property real reveal: 0
        Component.onCompleted: reveal = 1
        Behavior on reveal { ImpulseMove { time: 165 } }
        screen: root.hoverTarget.QsWindow.window?.screen ?? Quickshell.screens[0]

        anchors.left: !Config.options.bar.vertical || (Config.options.bar.vertical && !Config.options.bar.bottom)
        anchors.right: Config.options.bar.vertical && Config.options.bar.bottom
        anchors.top: Config.options.bar.vertical || (!Config.options.bar.vertical && !Config.options.bar.bottom)
        anchors.bottom: !Config.options.bar.vertical && Config.options.bar.bottom

        implicitWidth: popupBackground.implicitWidth + Appearance.sizes.elevationMargin * 2 + root.popupBackgroundMargin
        implicitHeight: popupBackground.implicitHeight + Appearance.sizes.elevationMargin * 2 + root.popupBackgroundMargin

        mask: Region {
            item: popupBackground
        }

        exclusionMode: ExclusionMode.Ignore
        exclusiveZone: 0
        margins {
            left: {
                if (!Config.options.bar.vertical) {
                    const center = root.QsWindow?.mapFromItem(root.hoverTarget, root.hoverTarget.width / 2, 0).x ?? 0
                    return Math.max(0, Math.min(center - popupWindow.implicitWidth / 2, popupWindow.screen.width - popupWindow.implicitWidth))
                }
                return Appearance.sizes.verticalBarWidth
            }
            top: {
                if (!Config.options.bar.vertical) return Appearance.sizes.barHeight;
                const center = root.QsWindow?.mapFromItem(root.hoverTarget, 0, root.hoverTarget.height / 2).y ?? 0
                return Math.max(0, Math.min(center - popupWindow.implicitHeight / 2, popupWindow.screen.height - popupWindow.implicitHeight))
            }
            right: Appearance.sizes.verticalBarWidth
            bottom: Appearance.sizes.barHeight
        }
        WlrLayershell.namespace: "quickshell:popup"
        WlrLayershell.layer: WlrLayer.Overlay

        StyledRectangularShadow {
            target: popupBackground
            opacity: popupWindow.reveal
        }

        Rectangle {
            id: popupBackground
            opacity: popupWindow.reveal
            readonly property real margin: 10
            anchors {
                fill: parent
                leftMargin: Appearance.sizes.elevationMargin + root.popupBackgroundMargin * (!popupWindow.anchors.left)
                rightMargin: Appearance.sizes.elevationMargin + root.popupBackgroundMargin * (!popupWindow.anchors.right)
                topMargin: Appearance.sizes.elevationMargin + root.popupBackgroundMargin * (!popupWindow.anchors.top)
                bottomMargin: Appearance.sizes.elevationMargin + root.popupBackgroundMargin * (!popupWindow.anchors.bottom)
            }
            implicitWidth: root.contentItem.implicitWidth + margin * 2
            implicitHeight: root.contentItem.implicitHeight + margin * 2
            color: Impulse.base
            radius: Impulse.panelRadius
            children: [root.contentItem]

            border.width: 1
            border.color: Appearance.colors.colLayer0Border
        }
    }
}
