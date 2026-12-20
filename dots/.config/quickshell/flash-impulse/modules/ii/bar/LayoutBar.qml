pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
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
    readonly property real inset: floating ? 16 : 6
    readonly property real sideWidth: Math.max(0, (width - center.width) / 2 - inset - 8)
    color: floating ? "transparent" : Impulse.bar
    property bool toolsOpen: false
    property real toolsProgress: toolsOpen ? 1 : 0
    Behavior on toolsProgress { ImpulseMove { time: 290; easing.type: Easing.InOutCubic } }
    readonly property bool showTools: toolsProgress >= 0.5
    readonly property real toolsOpacity: Math.abs(2 * toolsProgress - 1)
    Behavior on color { ColorAnimation { duration: Impulse.ms(205) } }

    component Section: Rectangle {
        id: section
        default property alias controls: row.data
        property bool central: false
        property real entrance: 1
        function enter() {
            if (Impulse.motion) arrival.restart()
        }
        Component.onCompleted: enter()
        Connections {
            target: root
            function onFloatingChanged() { section.enter() }
        }
        ImpulseMove {
            id: arrival
            target: section
            property: "entrance"
            from: 0
            to: 1
            time: section.central ? 460 : section.volume ? 395 : 340
        }
        opacity: 0.28 + 0.72 * entrance
        transform: Translate { y: (1 - section.entrance) * (Config.options.bar.bottom ? 19 : -19) }
        Behavior on color { ColorAnimation { duration: Impulse.ms(210) } }
        Behavior on implicitWidth { enabled: section.visible; ImpulseMove { time: 230 } }
        property bool volume: true
        property bool pinRight: false
        property real limit: root.sideWidth
        implicitHeight: root.floating ? 46 : central ? 36 : 44
        implicitWidth: row.implicitWidth > 0 ? Math.min(limit, row.implicitWidth + row.anchors.leftMargin + row.anchors.rightMargin) : 0
        y: root.floating ? (Config.options.bar.bottom ? 0 : root.height - height) : (root.height - height) / 2
        radius: height / 2
        color: root.floating ? Impulse.bar : central ? Impulse.surface : "transparent"
        border.width: root.floating ? 1 : 0
        border.color: Qt.alpha(Impulse.ink, 0.07)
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
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.right: parent.right
            // The clock stays still while the tray grows out to the left.
            width: Math.max(section.pinRight ? implicitWidth : 0, parent.width - anchors.leftMargin - anchors.rightMargin)
            anchors.leftMargin: 10
            anchors.rightMargin: section.volume && !section.central && root.floating ? 6 : 10
            spacing: root.narrow ? 5 : 10
        }
    }

    component Line: Rectangle {
        implicitWidth: 1
        implicitHeight: 17
        color: Impulse.line
    }
    Section {
        anchors.left: parent.left
        anchors.leftMargin: root.inset
        volume: false
        RippleButton {
            id: launcher
            implicitWidth: 31
            implicitHeight: 31
            buttonRadius: 16
            onClicked: {
                GlobalStates.layoutPickerOpen = !GlobalStates.layoutPickerOpen
                GlobalStates.sidebarRightOpen = true
            }
            ClippingRectangle {
                anchors.fill: parent
                radius: width / 2
                rotation: GlobalStates.layoutPickerOpen ? 24 : launcher.hovered ? -12 : 0
                Behavior on rotation { ImpulseMove { time: 345; easing.type: Easing.OutBack } }
                color: "transparent"
                Image {
                    anchors.fill: parent
                    source: Qt.resolvedUrl("../../../assets/icons/flash-impulse.svg")
                    sourceSize: Qt.size(62, 62)
                }
            }
            StyledToolTip { text: Translation.tr("Desktop layout") }
        }
        Loader {
            active: root.modules.leftSidebarButton && !root.narrow && Config.options.policies.ai !== 0
            visible: active
            sourceComponent: LeftSidebarButton {}
        }
        Line { visible: root.width > 950 && (leftDesktops.active || activeWindow.visible || leftTrack.visible) }
        Loader {
            id: leftDesktops
            active: root.floating && root.modules.workspaces
            visible: active
            sourceComponent: DesktopStrip { available: Math.min(375, root.sideWidth - 85) }
        }
        Line { visible: leftDesktops.active && activeWindow.visible }
        ActiveWindow {
            id: activeWindow
            visible: root.modules.activeWindow && root.width >= 950 && root.sideWidth - leftDesktops.implicitWidth > 235
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.maximumWidth: root.narrow ? 150 : 270
            Layout.fillHeight: true
            Layout.rightMargin: 5
        }
        Line { visible: leftTrack.visible && activeWindow.visible }
        BarTrack { narrow: root.narrow; id: leftTrack; visible: !root.floating && root.modules.media && root.width > 990 }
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
        Loader {
            active: !root.floating && root.modules.workspaces
            visible: active
            sourceComponent: DesktopStrip { available: center.limit - 22 }
        }
        BarTrack { narrow: root.narrow; id: centerTrack; visible: root.floating && root.modules.media && root.width >= 990 }
        Line { visible: centerTrack.visible && centerClock.visible }
        BarClockReadout { id: centerClock; showDate: root.modules.clockDate && root.width >= 1050; visible: root.floating && root.modules.clock }
        Line { visible: centerClock.visible && centerBell.visible }
        BarAlertButton { id: centerBell; visible: root.floating && root.modules.statusIcons }
    }
    Section {
        id: right
        pinRight: true
        anchors.right: parent.right
        anchors.rightMargin: root.inset
        // Reserve the actual localized labels and inter-item gaps before showing graphs.
        readonly property real room: {
            const gap = root.narrow ? 5 : 10
            let used = (root.floating ? 16 : 20) + 7 + 1 + gap
            for (const control of [toolsButton, keyboard, status, clockLine, rightBell, rightClock])
                if (control.visible) used += control.implicitWidth + gap
            return root.sideWidth - used - 3
        }
        BarMeters {
            id: meters
            Layout.leftMargin: 7
            opacity: root.toolsOpacity
            transform: Translate { x: root.toolsProgress * 28 }
            visible: !root.showTools && root.modules.resources && right.room > 220
            dense: right.room < 268
            graphs: root.floating && right.room > 425
        }
        Line { visible: meters.visible; opacity: root.toolsOpacity }
        SysTray {
            id: tray
            opacity: root.toolsOpacity
            transform: Translate { x: (root.toolsProgress - 1) * 28 }
            visible: root.modules.tray && hasItems && root.showTools
            showSeparator: false
            invertSide: Config.options.bar.bottom
        }
        UtilButtons {
            opacity: root.toolsOpacity
            transform: Translate { x: (root.toolsProgress - 1) * 28 }
            visible: root.modules.utilButtons && root.showTools && right.room > 150
        }
        RippleButton {
            id: toolsButton
            visible: root.modules.tray && tray.hasItems || root.modules.utilButtons
            implicitWidth: 24
            implicitHeight: 30
            buttonRadius: 12
            onClicked: root.toolsOpen = !root.toolsOpen
            MaterialSymbol {
                anchors.centerIn: parent
                rotation: (root.toolsProgress - (root.showTools ? 1 : 0)) * 160
                scale: 0.65 + 0.35 * root.toolsOpacity
                text: root.showTools ? "chevron_right" : "more_horiz"
                color: Impulse.muted
                iconSize: 19
            }
            StyledToolTip { text: Translation.tr("System tray") }
        }
        ImpulseText {
            id: keyboard
            visible: root.modules.statusIcons && HyprlandXkb.layoutCodes.length > 1 && root.width > 900
            roll: true
            text: HyprlandXkb.currentLayoutCode.split(":")[0].toUpperCase().slice(0, 3)
            weight: 670
            Layout.rightMargin: 3
        }
        RippleButton {
            id: status
            readonly property bool showBattery: root.modules.battery && Battery.available && root.width >= 920
            visible: root.modules.statusIcons || showBattery
            implicitWidth: icons.implicitWidth + 24
            implicitHeight: 34
            buttonRadius: 17
            toggled: GlobalStates.sidebarRightOpen
            colBackground: "transparent"
            colBackgroundHover: Impulse.surface
            colBackgroundToggled: Impulse.warmTint
            colBackgroundToggledHover: Qt.lighter(Impulse.warmTint, 1.05)
            onClicked: GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen
            RowLayout {
                id: icons
                anchors.centerIn: parent
                spacing: root.narrow ? 6 : 10
                component Symbol: MaterialSymbol {
                    id: symbol
                    transform: ImpulsePop { id: pop; item: symbol; hovered: status.hovered }
                    onTextChanged: pop.play()
                    Behavior on color { ColorAnimation { duration: Impulse.ms(165) } }
                    iconSize: 19
                    color: status.toggled ? Impulse.accent : Impulse.ink
                }
                Symbol { visible: root.modules.statusIcons; text: Network.materialSymbol }
                Symbol {
                    visible: root.modules.statusIcons && BluetoothStatus.available && root.width > 900
                    text: BluetoothStatus.connected ? "bluetooth_connected" : BluetoothStatus.enabled ? "bluetooth" : "bluetooth_disabled"
                }
                Symbol { visible: root.modules.statusIcons; text: Audio.sink?.audio?.muted ? "volume_off" : "volume_up" }
                Symbol { visible: root.modules.statusIcons && !!Audio.source?.audio?.muted; text: "mic_off" }
                MouseArea {
                    id: battery
                    visible: status.showBattery
                    implicitWidth: charge.implicitWidth
                    implicitHeight: 32
                    hoverEnabled: !Config.options.bar.tooltips.clickToShow
                    acceptedButtons: Qt.NoButton
                    RowLayout {
                        id: charge
                        anchors.centerIn: parent
                        spacing: 4
                        Symbol {
                            text: Battery.isCharging ? "battery_charging_full" : Battery.isLow ? "battery_alert" : "battery_full"
                            color: Battery.isLowAndNotCharging ? Appearance.m3colors.m3error : status.toggled ? Impulse.accent : Impulse.ink
                        }
                        ImpulseText {
                            roll: true
                            text: Math.round(Battery.percentage * 100) + "%"
                            color: status.toggled ? Impulse.accent : Impulse.ink
                            weight: 640
                        }
                    }
                    BatteryPopup { hoverTarget: battery }
                }
                Symbol {
                    text: "expand_more"
                    rotation: (status.toggled !== Config.options.bar.bottom) ? 180 : 0
                    Behavior on rotation { ImpulseMove { time: 285 } }
                }
            }
        }
        Line { id: clockLine; visible: !root.floating && root.width > 950 && (rightBell.visible || rightClock.visible) }
        BarAlertButton { id: rightBell; visible: !root.floating && root.modules.statusIcons && root.width > 900 }
        BarClockReadout { id: rightClock; showDate: root.modules.clockDate && root.width >= 1500; visible: !root.floating && root.modules.clock }
    }
}
