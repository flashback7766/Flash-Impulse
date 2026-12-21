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

    // Click menus have their own lifetime, independent of tooltip preferences.
    property bool manual: false
    property bool open: false
    property bool keyboard: false
    signal closeRequested()
    property bool fadeOnDismiss: manual
    property int displayTime: 1750
    property Timer clickTimeout: Timer { interval: root.displayTime }
    property Connections clickFeedback: Connections {
        target: root.hoverTarget
        enabled: !root.manual && Config.options.bar.tooltips.clickToShow
        function onClicked() {
            if (root.fadeOnDismiss && root.clickTimeout.running) root.clickTimeout.stop()
            else root.clickTimeout.restart()
        }
    }
    // Crossing neighboring icons should not create a stream of surfaces.
    readonly property bool hovering: !manual && !!hoverTarget?.visible && !Config.options.bar.tooltips.clickToShow
        && (hoverTarget.containsMouse ?? hoverTarget.hovered ?? false)
    property Timer hoverDelay: Timer {
        interval: 275
        running: root.hovering
        onTriggered: root.hoverReady = true
    }
    property bool hoverReady: false
    onHoveringChanged: {
        if (!hovering) hoverReady = false
        else if (retained) hoverReady = true
    }
    readonly property bool requested: !!hoverTarget?.visible
        && (manual ? open : Config.options.bar.tooltips.clickToShow ? clickTimeout.running : hoverReady)
    // Keep the surface mapped only for the exit transition. Moving directly
    // back onto the meter reverses the animation on the same surface.
    property bool retained: false
    property Timer dismiss: Timer {
        interval: 130
        onTriggered: root.retained = false
    }
    onRequestedChanged: {
        if (!fadeOnDismiss) return
        if (requested) {
            dismiss.stop()
            retained = true
        } else if (Impulse.motion) dismiss.restart()
        else retained = false
    }
    active: requested || retained

    component: PanelWindow {
        id: popupWindow
        color: "transparent"
        property bool ready: false
        property real reveal: ready && root.requested ? 1 : 0
        Component.onCompleted: ready = true
        Behavior on reveal { ImpulseMove { time: root.requested ? 165 : 115 } }
        screen: root.hoverTarget.QsWindow.window?.screen ?? Quickshell.screens[0]

        anchors.left: !Config.options.bar.vertical || (Config.options.bar.vertical && !Config.options.bar.bottom)
        anchors.right: Config.options.bar.vertical && Config.options.bar.bottom
        anchors.top: Config.options.bar.vertical || (!Config.options.bar.vertical && !Config.options.bar.bottom)
        anchors.bottom: !Config.options.bar.vertical && Config.options.bar.bottom

        implicitWidth: popupBackground.implicitWidth + Appearance.sizes.elevationMargin * 2 + root.popupBackgroundMargin
        implicitHeight: popupBackground.implicitHeight + Appearance.sizes.elevationMargin * 2 + root.popupBackgroundMargin

        mask: Region {
            item: root.requested ? popupBackground : null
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
        WlrLayershell.keyboardFocus: root.keyboard && root.requested ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        Shortcut {
            sequence: "Escape"
            enabled: root.keyboard && root.requested
            onActivated: root.closeRequested()
        }

        StyledRectangularShadow {
            target: popupBackground
            opacity: popupWindow.reveal
        }

        Rectangle {
            id: popupBackground
            enabled: root.requested
            transform: Translate {
                y: root.manual ? (Config.options.bar.bottom ? 4 : -4) * (1 - popupWindow.reveal) : 0
            }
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
