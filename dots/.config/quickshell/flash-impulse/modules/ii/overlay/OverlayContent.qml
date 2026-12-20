import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.widgets.widgetCanvas

Item {
    id: root
    focus: true

    // A pinned widget keeps this window alive. Let the other graphs and
    // animated images go after a short grace period, preserving editors.
    property bool warm: false
    Timer {
        running: !GlobalStates.overlayOpen && root.warm
        interval: 8000
        onTriggered: root.warm = false
    }
    Connections {
        target: GlobalStates
        function onOverlayOpenChanged() {
            if (GlobalStates.overlayOpen) root.warm = true;
        }
    }
    Component.onCompleted: warm = GlobalStates.overlayOpen

    Keys.onEscapePressed: event => {
        if (GlobalStates.overlayOpen) GlobalStates.overlayOpen = false;
        else event.accepted = false;
    }

    Rectangle {
        anchors.fill: parent
        color: Appearance.colors.colScrim
        visible: Config.options.overlay.darkenScreen && opacity > 0
        opacity: OverlayContext.reveal
    }

    WidgetCanvas {
        anchors.fill: parent
        onClicked: GlobalStates.overlayOpen = false

        OverlayTaskbar {
            z: 5
            anchors {
                horizontalCenter: parent.horizontalCenter
                top: parent.top
                topMargin: Math.min(50, Math.round(parent.height * 0.05))
            }
        }

        Repeater {
            model: ScriptModel {
                values: root.warm || GlobalStates.overlayOpen ? OverlayContext.openWidgets
                    : OverlayContext.openWidgets.filter(w => Persistent.states.overlay[w.identifier]?.pinned
                        || w.identifier === "notes" || w.identifier === "fpsLimiter")
                objectProp: "identifier"
            }
            delegate: OverlayWidgetDelegateChooser {}
        }
    }
}
