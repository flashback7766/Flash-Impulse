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
    readonly property real inset: floating ? 16 : 6
    readonly property real rowGap: narrow ? Impulse.iconGap : Impulse.controlInset
    readonly property int duplicateClock: DesktopClocks.duplicate(root.QsWindow.window?.screen?.name ?? "")
    // A changing clock must not switch the resource strip to the tray.
    // Measure the largest clock state once and only animate its own capsule.
    readonly property real reservedCenter: {
        if (!floating || !modules.clock) return center.width
        const divider = 1 + 2 * rowGap
        const media = centerTrack.visible ? centerTrack.implicitWidth + divider : 0
        const power = centerPower.visible ? centerPower.implicitWidth + divider : 0
        return Math.min(center.limit, 2 * Impulse.controlInset + media + centerClock.fullWidth + power)
    }
    readonly property real sideWidth: Math.max(0, (width - reservedCenter) / 2 - inset - 8)
    color: floating ? "transparent" : Impulse.bar
    property bool toolsOpen: false
    property real toolsProgress: toolsOpen ? 1 : 0
    Behavior on toolsProgress {
        enabled: Impulse.motion
        SmoothedAnimation { velocity: 1000 / Math.max(1, Impulse.ms(265)); maximumEasingTime: 60; reversingMode: SmoothedAnimation.Immediate }
    }
    Behavior on color { ColorAnimation { duration: Impulse.ms(205) } }

    component Section: Rectangle {
        id: section
        default property alias controls: row.data
        property bool central: false
        Behavior on color { ColorAnimation { duration: Impulse.ms(170) } }
        property bool volume: true
        property bool pinLeft: false
        property bool pinRight: false
        property real padScale: 1
        readonly property real targetWidth: row.implicitWidth > 0 ? Math.min(limit, row.implicitWidth + row.anchors.leftMargin + row.anchors.rightMargin) : 0
        // Icon, language, and active title changes can alter the natural width.
        Behavior on implicitWidth {
            enabled: section.visible && (section.pinRight
                || (section.pinLeft && Impulse.motion && section.implicitWidth > 0 && section.targetWidth > 0))
            ImpulseMove { time: section.pinLeft ? 205 : 165 }
        }
        property real limit: root.sideWidth
        implicitHeight: root.floating ? 46 : central ? 36 : 44
        implicitWidth: targetWidth
        y: root.floating ? (Config.options.bar.bottom ? 0 : root.height - height) : (root.height - height) / 2
        radius: root.floating ? Impulse.cardRadius : 0
        color: root.floating ? Impulse.bar : "transparent"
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
            anchors.left: section.pinLeft ? parent.left : undefined
            anchors.right: section.pinLeft ? undefined : parent.right
            // Keep the anchored edge fixed while the capsule width eases.
            width: section.pinLeft
                ? Math.min(implicitWidth, Math.max(0, section.limit - anchors.leftMargin - anchors.rightMargin))
                : Math.max(section.pinRight ? implicitWidth : 0, parent.width - anchors.leftMargin - anchors.rightMargin)
            anchors.leftMargin: Impulse.controlInset * section.padScale
            anchors.rightMargin: (section.volume && !section.central && root.floating ? Impulse.iconGap : Impulse.controlInset) * section.padScale
            spacing: root.rowGap
        }
    }

    component Line: Rectangle {
        implicitWidth: 1
        implicitHeight: 17
        color: Impulse.line
    }
    // Copy just the public readouts, in their current positions. Never walk
    // the full bar: titles, media, app icons and tray items stay on the desktop.
    function lockSections() {
        const sections = []
        function add(section, controls) {
            if (!section.visible || section.opacity <= 0 || section.width <= 0) return
            const glyphs = []
            function visit(item) {
                if (!item.visible || item.opacity < 0.5 || item.width <= 0 || item.height <= 0) return
                if (item instanceof Text) {
                    if (!item.text || item.text.length > 40) return
                    const p = item.mapToItem(section, 0, 0)
                    glyphs.push({x: p.x, y: p.y, w: item.width, h: item.height,
                        label: item.text, font: item.font, color: item.color,
                        horizontal: item.horizontalAlignment, vertical: item.verticalAlignment})
                    return
                }
                for (const child of item.visibleChildren) visit(child)
            }
            for (const item of controls) visit(item)
            sections.push({x: section.x, y: section.y, w: section.width, h: section.height,
                r: section.radius, alpha: section.opacity, mark: section === left, glyphs})
        }
        add(left, [leftDesktops])
        add(center, [centerClock, centerPower])
        add(right, [meters, toolsButton, keyboard, icons])
        return sections
    }
    Section {
        id: left
        pinLeft: true
        anchors.left: parent.left
        anchors.leftMargin: root.inset
        volume: false
        ImpulseButton {
            implicitWidth: Impulse.compactHeight
            implicitHeight: Impulse.compactHeight
            id: launcher
            onClicked: {
                GlobalStates.layoutPickerOpen = !GlobalStates.layoutPickerOpen
                GlobalStates.sidebarRightOpen = true
            }
            ImpulseMark {
                anchors.centerIn: parent
                ink: launcher.hovered ? Impulse.ink : Impulse.accent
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
        padScale: root.floating && !centerTrack.visible && !centerPower.visible && root.modules.clock ? centerClock.shownReveal : 1
        opacity: padScale
        Loader {
            active: !root.floating && root.modules.workspaces
            visible: active
            sourceComponent: DesktopStrip { available: center.limit - 22 }
        }
        BarTrack { narrow: root.narrow; id: centerTrack; visible: root.floating && root.modules.media && root.width >= 990 }
        Line {
            id: centerLeftLine
            readonly property real reveal: !centerTrack.visible ? 0
                : centerPower.visible ? 1
                : (root.floating && root.modules.clock) ? centerClock.shownReveal : 0
            visible: reveal > 0
            implicitWidth: reveal
            opacity: reveal
            Layout.leftMargin: -root.rowGap * (1 - reveal)
        }
        BarClockReadout {
            id: centerClock
            showDate: root.modules.clockDate && root.width >= 1050
            duplicate: root.duplicateClock
            visible: root.floating && root.modules.clock && shownReveal > 0
            Layout.leftMargin: centerTrack.visible ? -root.rowGap * (1 - shownReveal) : 0
        }
        Line {
            id: centerRightLine
            readonly property real reveal: (root.floating && root.modules.clock && centerPower.visible) ? centerClock.shownReveal : 0
            visible: reveal > 0
            implicitWidth: reveal
            opacity: reveal
            Layout.leftMargin: -root.rowGap * (1 - reveal)
            Layout.rightMargin: !centerTrack.visible ? -root.rowGap * (1 - reveal) : 0
        }
        BarPowerButton { id: centerPower; visible: root.floating && root.modules.statusIcons }
    }
    Section {
        id: right
        pinRight: true
        anchors.right: parent.right
        anchors.rightMargin: root.inset
        // Reserve the actual localized labels and inter-item gaps before showing graphs.
        readonly property real room: {
            const gap = root.rowGap
            let used = Impulse.controlInset + (root.floating ? Impulse.iconGap : Impulse.controlInset) + 7 + 1 + gap
            if (root.modules.resources && slot.trayWidth > 0) used += toolsButton.implicitWidth + gap
            for (const control of [keyboard, status, rightPower])
                if (control.visible) used += control.implicitWidth + gap
            if (!root.floating && root.modules.clock) used += rightClock.fullWidth + gap
            if (!root.floating && root.width > 950 && (rightPower.visible || root.modules.clock)) used += 1 + gap
            return root.sideWidth - used - 3
        }
        // The same slot holds both rows. Neither opacity nor the tray's
        // expanded state participates in measuring the surrounding bar.
        Item {
            id: slot
            readonly property bool withMeters: root.modules.resources && right.room >= meters.implicitWidth && meters.implicitWidth > 0
            readonly property bool showTray: root.modules.tray && tray.hasItems
            readonly property bool showUtils: root.modules.utilButtons
            readonly property real trayWidth: (showTray ? tray.implicitWidth : 0)
                + (showUtils ? utilities.implicitWidth : 0) + (showTray && showUtils ? 10 : 0)
            readonly property real t: withMeters && toolsButton.visible ? root.toolsProgress : withMeters ? 0 : 1
            implicitWidth: Math.max(0, Math.min(right.room, Math.max(withMeters ? meters.implicitWidth : 0, trayWidth)))
            implicitHeight: 36
            Layout.leftMargin: 3
            visible: implicitWidth > 0
            clip: true

            BarMeters {
                id: meters
                anchors.centerIn: parent
                available: right.room
                opacity: 1 - Impulse.phase(slot.t, 0, 0.70)
                transform: Translate { y: -9 * Impulse.phase(slot.t, 0, 0.72) }
                visible: root.modules.resources
                enabled: slot.withMeters && slot.t < 0.5
                dense: right.room < 268
                graphs: root.floating && right.room > 425
            }
            Flickable {
                anchors.fill: parent
                contentWidth: Math.max(width, slot.trayWidth)
                contentHeight: height
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.HorizontalFlick
                interactive: contentWidth > width
                opacity: Impulse.phase(slot.t, 0.30, 1)
                transform: Translate { y: 9 * (1 - Impulse.phase(slot.t, 0.28, 1)) }
                visible: opacity > 0
                enabled: slot.t >= 0.5
                Row {
                    anchors.centerIn: parent
                    spacing: 10
                    SysTray {
                        id: tray
                        anchors.verticalCenter: parent.verticalCenter
                        visible: slot.showTray
                        showSeparator: false
                        invertSide: Config.options.bar.bottom
                    }
                    UtilButtons {
                        id: utilities
                        anchors.verticalCenter: parent.verticalCenter
                        visible: slot.showUtils
                    }
                }
            }
        }
        Line { visible: slot.visible }
        ImpulseButton {
            id: toolsButton
            visible: slot.withMeters && slot.trayWidth > 0
            implicitWidth: 24
            implicitHeight: Impulse.compactHeight
            buttonRadius: Impulse.controlRadius
            onClicked: {
                if (root.toolsOpen) tray.closeOverflowMenu()
                root.toolsOpen = !root.toolsOpen
            }
            MaterialSymbol {
                anchors.centerIn: parent
                text: "chevron_left"
                rotation: 180 * root.toolsProgress
                color: Impulse.muted
                iconSize: 19
            }
            StyledToolTip { text: Translation.tr("System tray") }
        }
        ImpulseText {
            id: keyboard
            visible: root.modules.statusIcons && HyprlandXkb.layoutCodes.length > 1 && root.width > 900
            text: HyprlandXkb.currentLayoutCode.split(":")[0].toUpperCase().slice(0, 3)
            weight: 670
            Layout.rightMargin: 3
        }
        ImpulseButton {
            id: status
            readonly property bool showBattery: root.modules.battery && Battery.available && root.width >= 920
            visible: root.modules.statusIcons || showBattery
            implicitWidth: icons.implicitWidth + 24
            implicitHeight: Impulse.controlHeight
            buttonRadius: Impulse.controlRadius
            toggled: GlobalStates.sidebarRightOpen
            colBackground: "transparent"
            colBackgroundHover: Impulse.surface
            colBackgroundToggled: Impulse.surface
            colBackgroundToggledHover: Impulse.field
            onClicked: GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen
            Rectangle {
                id: statusLine
                property real reveal: status.toggled ? 1 : 0
                Behavior on reveal { ImpulseMove { time: status.toggled ? 300 : 170 } }
                anchors.right: parent.right
                anchors.rightMargin: 11
                anchors.bottom: parent.bottom
                width: (parent.width - 22) * reveal
                height: 1
                opacity: 0.72 * reveal
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "transparent" }
                    GradientStop { position: 1; color: Impulse.accent }
                }
            }
            RowLayout {
                id: icons
                anchors.centerIn: parent
                spacing: root.narrow ? 6 : 10
                component Symbol: MaterialSymbol {
                    Behavior on color { ColorAnimation { duration: Impulse.ms(165) } }
                    iconSize: 19
                    color: Impulse.ink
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
                    acceptedButtons: Config.options.bar.tooltips.clickToShow ? Qt.LeftButton : Qt.NoButton
                    RowLayout {
                        id: charge
                        anchors.centerIn: parent
                        spacing: 4
                        Symbol {
                            text: Battery.isCharging ? "battery_charging_full" : Battery.isLow ? "battery_alert" : "battery_full"
                            color: Battery.isLowAndNotCharging ? Appearance.m3colors.m3error : Impulse.ink
                        }
                        ImpulseText {
                            text: Math.round(Battery.percentage * 100) + "%"
                            color: Impulse.ink
                            weight: 640
                        }
                    }
                    BatteryPopup { hoverTarget: battery }
                }
                Symbol {
                    text: "expand_more"
                    color: status.toggled ? Impulse.accent : Impulse.muted
                    rotation: (status.toggled !== Config.options.bar.bottom) ? 180 : 0
                    Behavior on rotation { ImpulseMove { time: 185 } }
                }
            }
        }
        Line {
            id: clockLine
            readonly property real reveal: (root.floating || root.width <= 950) ? 0
                : rightPower.visible ? 1
                : root.modules.clock ? rightClock.shownReveal : 0
            visible: reveal > 0
            implicitWidth: reveal
            opacity: reveal
            Layout.leftMargin: -root.rowGap * (1 - reveal)
        }
        BarPowerButton { id: rightPower; visible: !root.floating && root.modules.statusIcons && root.width > 900 }
        BarClockReadout {
            id: rightClock
            showDate: root.modules.clockDate && root.width >= 1500
            duplicate: root.duplicateClock
            visible: !root.floating && root.modules.clock && shownReveal > 0
            Layout.leftMargin: (slot.visible || toolsButton.visible || keyboard.visible || status.visible || clockLine.visible || rightPower.visible)
                ? -root.rowGap * (1 - shownReveal) : 0
        }
    }
}
