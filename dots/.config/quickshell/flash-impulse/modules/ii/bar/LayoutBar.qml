pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.ii.bar.weather
import qs.services

Rectangle {
    id: root
    readonly property bool floating: Appearance.sizes.floatingBar
    readonly property var modules: Config.options.bar.modules
    readonly property bool narrow: width < 1280
    readonly property real inset: floating ? Math.max(10, Appearance.sizes.hyprlandGapsOut) : 12
    readonly property real sideWidth: Math.max(0, (width - center.width) / 2 - inset - 8)
    color: floating ? "transparent" : Appearance.colors.colLayer0

    component Section: Rectangle {
        id: section
        default property alias controls: row.data
        property bool central: false
        property bool volume: true
        property real limit: root.sideWidth
        implicitHeight: root.floating ? 46 : central ? 36 : 44
        implicitWidth: row.implicitWidth > 0 ? Math.min(limit, row.implicitWidth + 20) : 0
        y: root.floating ? (Config.options.bar.bottom ? 0 : root.height - height) : (root.height - height) / 2
        radius: height / 2
        color: root.floating ? Appearance.colors.colLayer0 : central ? Appearance.colors.colLayer1 : "transparent"
        border.width: root.floating ? 1 : 0
        border.color: Appearance.colors.colLayer0Border
        clip: true

        FocusedScrollMouseArea {
            anchors.fill: parent
            onScrollUp: section.volume ? Audio.incrementVolume() : Brightness.increaseBrightness()
            onScrollDown: section.volume ? Audio.decrementVolume() : Brightness.decreaseBrightness()
            onMovedAway: {
                if (section.volume) GlobalStates.osdVolumeOpen = false
                else GlobalStates.osdBrightnessOpen = false
            }
            onClicked: {
                if (section.volume) GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen
                else GlobalStates.sidebarLeftOpen = !GlobalStates.sidebarLeftOpen
            }
        }
        RowLayout {
            id: row
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            spacing: root.narrow ? 5 : 10
        }
    }

    component Track: Loader {
        visible: active
        Layout.minimumWidth: 28
        Layout.preferredWidth: root.modules.mediaTitle && !root.narrow ? Config.options.bar.mediaTitleWidth : 30
        Layout.fillHeight: true
        sourceComponent: Media {}
    }
    component Desktops: Loader {
        visible: active
        Layout.fillHeight: true
        sourceComponent: Workspaces {
            workspaceButtonWidth: Math.max(14, Math.min(30, (root.narrow ? 220 : 380) / Math.max(1, Config.options.bar.workspaces.shown)))
        }
    }
    component TimeAndAlerts: RowLayout {
        spacing: 8
        ClockWidget {
            visible: root.modules.clock
            showDate: root.modules.clockDate && root.width >= 1530
        }
        RippleButton {
            visible: root.modules.statusIcons
            implicitWidth: bell.implicitWidth + 10
            implicitHeight: 34
            buttonRadius: 17
            onClicked: GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen
            Row {
                id: bell
                anchors.centerIn: parent
                spacing: 4
                MaterialSymbol {
                    text: Notifications.silent ? "notifications_paused" : "notifications"
                    fill: Notifications.unread > 0 ? 1 : 0
                    iconSize: 19
                }
                StyledText {
                    visible: Notifications.unread > 0
                    text: Notifications.unread
                    font.pixelSize: 12
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }
    }

    Section {
        anchors.left: parent.left
        anchors.leftMargin: root.inset
        volume: false
        RippleButton {
            implicitWidth: 30
            implicitHeight: 30
            buttonRadius: 15
            onClicked: {
                GlobalStates.layoutPickerOpen = !GlobalStates.layoutPickerOpen
                GlobalStates.sidebarRightOpen = true
            }
            Image {
                anchors.fill: parent
                source: Qt.resolvedUrl("../../../assets/icons/flash-impulse.svg")
                sourceSize: Qt.size(60, 60)
            }
            StyledToolTip { text: Translation.tr("Desktop layout") }
        }
        Loader {
            active: root.modules.leftSidebarButton && !root.narrow && Config.options.policies.ai !== 0
            visible: active
            sourceComponent: LeftSidebarButton {}
        }
        Desktops { active: root.floating && root.modules.workspaces }
        ActiveWindow {
            visible: root.modules.activeWindow && root.width >= 1000
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.maximumWidth: root.narrow ? 130 : 260
            Layout.fillHeight: true
            Layout.leftMargin: 6
        }
        Track { active: !root.floating && root.modules.media && root.width >= 1000 }
        UtilButtons { visible: root.modules.utilButtons && !root.narrow }
        Loader {
            active: Config.options.bar.weather.enable && root.width >= 1500
            visible: active
            sourceComponent: WeatherBar {}
        }
    }
    Section {
        id: center
        central: true
        limit: root.width * 0.42
        anchors.horizontalCenter: parent.horizontalCenter
        Desktops { active: !root.floating && root.modules.workspaces }
        Track { active: root.floating && root.modules.media && root.width >= 1000 }
        TimeAndAlerts { visible: root.floating }
    }
    Section {
        anchors.right: parent.right
        anchors.rightMargin: root.inset
        BarMeters {
            // Leave priority to the tray, clock and system controls.
            readonly property real room: root.sideWidth - (tray.visible ? tray.implicitWidth + 10 : 0)
            visible: root.modules.resources && room > (root.floating ? 545 : 725)
            graphs: root.floating && room > 685
        }
        SysTray {
            id: tray
            visible: root.modules.tray && hasItems && !root.narrow
            showSeparator: false
            invertSide: Config.options.bar.bottom
        }
        HyprlandXkbIndicator { Layout.alignment: Qt.AlignVCenter; visible: active && root.modules.statusIcons }
        RippleButton {
            id: status
            visible: root.modules.statusIcons
            implicitWidth: icons.implicitWidth + 22
            implicitHeight: 34
            buttonRadius: 17
            toggled: GlobalStates.sidebarRightOpen
            colBackground: Appearance.colors.colPrimaryContainer
            colBackgroundHover: Appearance.colors.colPrimaryContainerHover
            onClicked: GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen
            RowLayout {
                id: icons
                spacing: 7
                anchors.centerIn: parent
                component Symbol: MaterialSymbol {
                    iconSize: 19
                    color: status.toggled ? Appearance.colors.colOnPrimary : Appearance.colors.colOnPrimaryContainer
                }
                Symbol { text: Network.materialSymbol }
                Symbol {
                    visible: BluetoothStatus.available && root.width >= 950
                    text: BluetoothStatus.connected ? "bluetooth_connected" : BluetoothStatus.enabled ? "bluetooth" : "bluetooth_disabled"
                }
                Symbol { text: Audio.sink?.audio?.muted ? "volume_off" : "volume_up" }
                Symbol { visible: Audio.source?.audio?.muted ?? false; text: "mic_off" }
                Symbol { text: status.toggled ? "expand_less" : "expand_more" }
            }
        }
        MouseArea {
            id: battery
            visible: root.modules.battery && Battery.available && root.width >= 950
            implicitWidth: charge.implicitWidth
            implicitHeight: 36
            hoverEnabled: !Config.options.bar.tooltips.clickToShow
            RowLayout {
                id: charge
                anchors.centerIn: parent
                spacing: 3
                MaterialSymbol {
                    text: Battery.isCharging ? "battery_charging_full" : Battery.isLow ? "battery_alert" : "battery_full"
                    iconSize: 18
                    color: Battery.isLowAndNotCharging ? Appearance.m3colors.m3error : Appearance.colors.colOnLayer0
                }
                StyledText {
                    text: Math.round(Battery.percentage * 100) + "%"
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                }
            }
            BatteryPopup { hoverTarget: battery }
        }
        TimeAndAlerts { visible: !root.floating }
    }
}
