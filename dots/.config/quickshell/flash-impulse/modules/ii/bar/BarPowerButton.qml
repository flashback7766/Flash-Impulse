pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.UPower
import qs.modules.common
import qs.modules.common.models.quickToggles
import qs.modules.common.widgets
import qs.services

ImpulseButton {
    id: root
    implicitWidth: 32
    implicitHeight: Impulse.compactHeight
    property bool menuOpen: false
    Accessible.name: power.name + " · " + Translation.tr(power.statusText)
    onClicked: {
        menuOpen = false
        power.mainAction()
    }
    holdForMenu: true
    altAction: () => menuOpen = !menuOpen
    toggled: menuOpen
    onVisibleChanged: if (!visible) {
        menuOpen = false
        showHint = false
    }
    Connections {
        target: root.QsWindow.window
        function onVisibleChanged() {
            if (!root.QsWindow.window?.visible) root.menuOpen = false
        }
    }
    property bool showHint: false

    PowerProfilesToggle { id: power }

    function tint(profile: int): color {
        if (profile === PowerProfile.PowerSaver) return Impulse.dark ? "#80dab5" : "#156947"
        if (profile === PowerProfile.Performance) return Impulse.accent
        return Impulse.ink
    }

    Repeater {
        model: power.profiles
        delegate: MaterialSymbol {
            required property int modelData
            anchors.centerIn: parent
            text: power.symbolFor(modelData)
            iconSize: 19
            color: root.tint(modelData)
            opacity: modelData === power.current ? 1 : 0
            scale: 0.82 + opacity * 0.18
            Behavior on opacity { NumberAnimation { duration: Impulse.ms(200); easing.type: Easing.InOutSine } }
        }
    }

    Timer {
        interval: 420
        running: root.hovered && !root.menuOpen
        onTriggered: root.showHint = true
    }
    onHoveredChanged: if (!hovered) root.showHint = false
    onMenuOpenChanged: if (menuOpen) root.showHint = false

    StyledPopup {
        hoverTarget: root
        manual: true
        open: root.visible && root.showHint && !root.menuOpen
        ImpulseText {
            anchors.centerIn: parent
            text: Translation.tr(power.statusText)
        }
    }
    HyprlandFocusGrab {
        windows: [menu.item, root.QsWindow.window]
        active: root.menuOpen && !!menu.item
        onCleared: root.menuOpen = false
    }
    StyledPopup {
        id: menu
        hoverTarget: root
        manual: true
        open: root.menuOpen
        keyboard: true
        onCloseRequested: root.menuOpen = false
        ColumnLayout {
            anchors.centerIn: parent
            spacing: Impulse.textGap
            Repeater {
                model: power.profiles
                delegate: ImpulseButton {
                    id: option
                    required property int modelData
                    Layout.fillWidth: true
                    implicitHeight: Impulse.touchHeight
                    implicitWidth: Math.max(172, row.implicitWidth + 20)
                    toggled: power.current === modelData
                    Accessible.name: title.text
                    onClicked: {
                        power.selectProfile(modelData)
                        root.menuOpen = false
                    }
                    RowLayout {
                        id: row
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: Impulse.gap
                        MaterialSymbol {
                            text: power.symbolFor(option.modelData)
                            iconSize: 18
                            color: root.tint(option.modelData)
                        }
                        ImpulseText {
                            id: title
                            Layout.fillWidth: true
                            text: Translation.tr(power.labelFor(option.modelData))
                        }
                        MaterialSymbol {
                            text: "check"
                            iconSize: 16
                            color: Impulse.accent
                            opacity: option.toggled ? 1 : 0
                        }
                    }
                }
            }
        }
    }
}
