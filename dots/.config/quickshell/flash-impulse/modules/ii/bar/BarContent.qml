import qs.modules.ii.bar.weather
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

Item { // Bar content region
    id: root

    property var screen: root.QsWindow.window?.screen
    property var brightnessMonitor: Brightness.getMonitorForScreen(screen)
    property real useShortenedForm: (Appearance.sizes.barHellaShortenScreenWidthThreshold >= screen?.width) ? 2 : (Appearance.sizes.barShortenScreenWidthThreshold >= screen?.width) ? 1 : 0

    readonly property var modules: Config.options.bar.modules

    // Keep the two groups equal so the workspaces stay centred. Reserve both
    // outside controls before giving any spare space to an elidable track title.
    readonly property real groupBudget: {
        const workspaces = modules.workspaces ? middleCenterGroup.implicitWidth : 0
        const gaps = middleSection.spacing + 8 + (Config.options.bar.borderless ? middleSection.spacing + 1 : 0)
        const left = Appearance.rounding.screenRounding
            + (modules.leftSidebarButton ? leftSidebarButton.implicitWidth : 0)
            + (modules.activeWindow && useShortenedForm === 0 ? 110 : 0)
        return Math.max(0, Math.floor((root.width - workspaces) / 2 - gaps - Math.max(left, rightSectionRowLayout.implicitWidth)))
    }
    readonly property real centerSideModuleWidth: {
        const resources = modules.resources ? resourcesWidget.implicitWidth : 0
        const media = modules.media && useShortenedForm < 2 ? (modules.mediaTitle ? Config.options.bar.mediaTitleWidth : 46) : 0
        const left = resources + media + leftCenterGroup.sidePadding * 2
        const floor = useShortenedForm === 2 ? Appearance.sizes.barCenterSideModuleWidthHellaShortened
            : useShortenedForm === 1 ? Math.min(Config.options.bar.centerModuleMinWidth, Appearance.sizes.barCenterSideModuleWidthShortened)
            : Config.options.bar.centerModuleMinWidth
        return Math.min(groupBudget, Math.max(left, rightCenterGroupContent.contentWidth, floor))
    }

    component VerticalBarSeparator: Rectangle {
        Layout.topMargin: Appearance.sizes.baseBarHeight / 3
        Layout.bottomMargin: Appearance.sizes.baseBarHeight / 3
        Layout.fillHeight: true
        implicitWidth: 1
        color: Appearance.colors.colOutlineVariant
    }

    // Background shadow
    Loader {
        active: Config.options.bar.showBackground && Config.options.bar.cornerStyle === 1 && Config.options.bar.floatStyleShadow
        anchors.fill: barBackground
        sourceComponent: StyledRectangularShadow {
            anchors.fill: undefined // The loader's anchors act on this, and this should not have any anchor
            target: barBackground
        }
    }
    // Background
    Rectangle {
        id: barBackground
        anchors {
            fill: parent
            margins: Config.options.bar.cornerStyle === 1 ? (Appearance.sizes.hyprlandGapsOut) : 0 // idk why but +1 is needed
        }
        color: Config.options.bar.showBackground ? Appearance.colors.colLayer0 : "transparent"
        radius: Config.options.bar.cornerStyle === 1 ? Appearance.rounding.windowRounding : 0
        border.width: (Config.options.bar.showBackground && Config.options.bar.cornerStyle === 1) ? 1 : 0
        border.color: Appearance.colors.colLayer0Border
    }

    FocusedScrollMouseArea { // Left side | scroll to change brightness
        id: barLeftSideMouseArea

        anchors {
            top: parent.top
            bottom: parent.bottom
            left: parent.left
            right: middleSection.left
            rightMargin: 8 // Clear space before the resources/media capsule
        }
        implicitWidth: leftSectionRowLayout.implicitWidth
        implicitHeight: Appearance.sizes.baseBarHeight

        onScrollDown: Brightness.decreaseBrightness()
        onScrollUp: Brightness.increaseBrightness()
        onMovedAway: GlobalStates.osdBrightnessOpen = false
        onClicked: event => {
            if (event.button === Qt.LeftButton)
                GlobalStates.sidebarLeftOpen = !GlobalStates.sidebarLeftOpen;
        }

        // Visual content
        ScrollHint {
            reveal: barLeftSideMouseArea.hovered
            icon: Hyprsunset.gamma === 100 ? "light_mode" : "wb_twilight"
            tooltipText: Translation.tr("Scroll to change brightness")
            side: "left"
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
        }

        RowLayout {
            id: leftSectionRowLayout
            anchors.fill: parent
            spacing: 0

            LeftSidebarButton { // Left sidebar button
                id: leftSidebarButton
                Layout.alignment: Qt.AlignVCenter
                Layout.leftMargin: Appearance.rounding.screenRounding
                visible: root.modules.leftSidebarButton
                colBackground: barLeftSideMouseArea.hovered ? Appearance.colors.colLayer1Hover : ColorUtils.transparentize(Appearance.colors.colLayer1Hover, 1)

                StandaloneBackdrop {
                    anchors.fill: parent
                }
            }

            ActiveWindow {
                // 18 rather than 10: the title's capsule bleeds 10px left of the
                // text, so this is what actually decides the gap to the button.
                Layout.leftMargin: 18 + (leftSidebarButton.visible ? 0 : Appearance.rounding.screenRounding)
                Layout.rightMargin: Appearance.rounding.screenRounding
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.fillHeight: true
                visible: root.modules.activeWindow && root.useShortenedForm === 0
            }
        }
    }

    Row { // Middle section
        id: middleSection
        anchors {
            top: parent.top
            bottom: parent.bottom
            horizontalCenter: parent.horizontalCenter
        }
        spacing: Impulse.tightGap

        BarGroup {
            id: leftCenterGroup
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: root.centerSideModuleWidth
            visible: root.modules.resources || (root.modules.media && root.useShortenedForm < 2)

            Resources {
                id: resourcesWidget
                visible: root.modules.resources
                Layout.minimumWidth: 0
                alwaysShowAllResources: root.useShortenedForm === 2 || root.groupBudget < 366
                Layout.fillWidth: root.useShortenedForm === 2
            }

            Media {
                visible: root.modules.media && root.useShortenedForm < 2
                    && (!root.modules.resources || root.groupBudget >= resourcesWidget.implicitWidth + leftCenterGroup.sidePadding * 2 + 24)
                Layout.fillWidth: true
                // Without this, a RowLayout child's minimum width defaults to
                // its implicitWidth — here, the circle plus the *unelided*
                // track title. Five resource chips already crowd this capsule,
                // so that minimum routinely exceeded what was left, and rather
                // than shrink the text just refused to. Down to 0, eliding
                // takes over and the title shrinks instead of the whole
                // module getting shoved into an unreadable sliver.
                Layout.minimumWidth: 0
            }
        }

        VerticalBarSeparator {
            visible: Config.options?.bar.borderless
        }

        BarGroup {
            id: middleCenterGroup
            anchors.verticalCenter: parent.verticalCenter
            visible: root.modules.workspaces
            // No padding override: Workspaces has never had a widgetPadding, so
            // this read was always undefined and the group has always been
            // drawing with BarGroup's default. Kept the behaviour, dropped the
            // warning it logged once per monitor on every startup.

            Workspaces {
                id: workspacesWidget
                Layout.fillHeight: true
                MouseArea {
                    // Right-click to toggle overview
                    anchors.fill: parent
                    acceptedButtons: Qt.RightButton

                    onClicked: event => {
                        if (event.button === Qt.RightButton) {
                            GlobalStates.overviewOpen = !GlobalStates.overviewOpen;
                        }
                    }
                }
            }
        }

        VerticalBarSeparator {
            visible: Config.options?.bar.borderless
        }

        MouseArea {
            id: rightCenterGroup
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: root.centerSideModuleWidth
            implicitHeight: rightCenterGroupContent.implicitHeight
            enabled: contentShown
            readonly property bool contentShown: (root.modules.clock && classicClock.active) || classicUtilities.visible || classicBattery.visible
            opacity: contentShown ? 1 : 0
            Behavior on opacity { ImpulseMove { time: 205 } }

            onClicked: {
                GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen;
            }

            BarGroup {
                id: rightCenterGroupContent
                anchors.fill: parent

                BarClockReadout {
                    id: classicClock
                    visible: root.modules.clock && shownReveal > 0
                    duplicate: DesktopClocks.duplicate(root.QsWindow.window?.screen?.name ?? "")
                    showDate: (root.modules.clockDate && root.useShortenedForm < 2)
                    Layout.alignment: Qt.AlignVCenter
                    Layout.fillWidth: true
                }

                UtilButtons {
                    id: classicUtilities
                    visible: (root.modules.utilButtons && root.useShortenedForm === 0)
                    Layout.alignment: Qt.AlignVCenter
                }

                BatteryIndicator {
                    id: classicBattery
                    visible: (root.modules.battery && root.useShortenedForm < 2 && Battery.available)
                    Layout.alignment: Qt.AlignVCenter
                }
            }
        }
    }

    FocusedScrollMouseArea { // Right side | scroll to change volume
        id: barRightSideMouseArea

        anchors {
            top: parent.top
            bottom: parent.bottom
            left: middleSection.right
            leftMargin: 8 // Clear space after the clock/util-buttons capsule
            right: parent.right
        }
        implicitWidth: rightSectionRowLayout.implicitWidth
        implicitHeight: Appearance.sizes.baseBarHeight

        onScrollDown: Audio.decrementVolume();
        onScrollUp: Audio.incrementVolume();
        onMovedAway: GlobalStates.osdVolumeOpen = false;
        onClicked: event => {
            if (event.button === Qt.LeftButton) {
                GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen;
            }
        }

        // Visual content
        ScrollHint {
            reveal: barRightSideMouseArea.hovered
            icon: "volume_up"
            tooltipText: Translation.tr("Scroll to change volume")
            side: "right"
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
        }

        RowLayout {
            id: rightSectionRowLayout
            anchors.fill: parent
            spacing: Impulse.iconGap
            layoutDirection: Qt.RightToLeft

            RippleButton { // Right sidebar button
                id: rightSidebarButton

                visible: root.modules.statusIcons
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                Layout.rightMargin: Appearance.rounding.screenRounding
                Layout.fillWidth: false

                implicitWidth: indicatorsRowLayout.implicitWidth + 10 * 2
                implicitHeight: indicatorsRowLayout.implicitHeight + 5 * 2

                buttonRadius: Appearance.rounding.small
                colBackground: barRightSideMouseArea.hovered ? Appearance.colors.colLayer1Hover : ColorUtils.transparentize(Appearance.colors.colLayer1Hover, 1)

                StandaloneBackdrop {
                    anchors.fill: parent
                }
                colBackgroundHover: Appearance.colors.colLayer1Hover
                colRipple: Appearance.colors.colLayer1Active
                colBackgroundToggled: Appearance.colors.colSecondaryContainer
                colBackgroundToggledHover: Appearance.colors.colSecondaryContainerHover
                colRippleToggled: Appearance.colors.colSecondaryContainerActive
                toggled: GlobalStates.sidebarRightOpen
                property color colText: toggled ? Appearance.colors.colOnSecondaryContainer : Appearance.colors.colOnLayer0

                Behavior on colText {
                    animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
                }

                onClicked: {
                    GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen;
                }

                RowLayout {
                    id: indicatorsRowLayout
                    anchors.centerIn: parent
                    property real realSpacing: root.useShortenedForm === 2 ? 7 : 15
                    spacing: 0

                    Revealer {
                        reveal: Audio.sink?.audio?.muted ?? false
                        Layout.fillHeight: true
                        Layout.rightMargin: reveal ? indicatorsRowLayout.realSpacing : 0
                        Behavior on Layout.rightMargin {
                            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                        }
                        MaterialSymbol {
                            text: "volume_off"
                            iconSize: Appearance.font.pixelSize.larger
                            color: rightSidebarButton.colText
                        }
                    }
                    Revealer {
                        reveal: Audio.source?.audio?.muted ?? false
                        Layout.fillHeight: true
                        Layout.rightMargin: reveal ? indicatorsRowLayout.realSpacing : 0
                        Behavior on Layout.rightMargin {
                            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                        }
                        MaterialSymbol {
                            text: "mic_off"
                            iconSize: Appearance.font.pixelSize.larger
                            color: rightSidebarButton.colText
                        }
                    }
                    HyprlandXkbIndicator {
                        Layout.alignment: Qt.AlignVCenter
                        Layout.rightMargin: indicatorsRowLayout.realSpacing
                        color: rightSidebarButton.colText
                    }
                    Revealer {
                        reveal: Notifications.silent || Notifications.unread > 0
                        Layout.fillHeight: true
                        Layout.rightMargin: reveal ? indicatorsRowLayout.realSpacing : 0
                        implicitHeight: reveal ? notificationUnreadCount.implicitHeight : 0
                        implicitWidth: reveal ? notificationUnreadCount.implicitWidth : 0
                        Behavior on Layout.rightMargin {
                            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                        }
                        NotificationUnreadCount {
                            id: notificationUnreadCount
                        }
                    }
                    MaterialSymbol {
                        text: Network.materialSymbol
                        iconSize: Appearance.font.pixelSize.larger
                        color: rightSidebarButton.colText
                    }
                    MaterialSymbol {
                        Layout.leftMargin: indicatorsRowLayout.realSpacing
                        visible: BluetoothStatus.available
                        text: BluetoothStatus.connected ? "bluetooth_connected" : BluetoothStatus.enabled ? "bluetooth" : "bluetooth_disabled"
                        iconSize: Appearance.font.pixelSize.larger
                        color: rightSidebarButton.colText
                    }
                }
            }

            // Nothing in the tray means no tray, rather than an empty capsule
            // parked next to the indicators — and it widens and narrows into
            // place instead of blinking, since apps come and go from the tray
            // while you are looking at the bar.
            Revealer {
                id: sysTrayRevealer
                reveal: root.modules.tray && root.useShortenedForm === 0 && sysTray.hasItems
                Layout.fillHeight: true
                // Sized explicitly rather than from childrenRect: the tray keeps
                // its own width throughout and is clipped, so the icons slide
                // out of view instead of being squeezed into nothing. The extra
                // 16 and 8 are the capsule's bleed past the icons — inside the
                // clip now, where before they were layout margins.
                implicitWidth: reveal ? sysTray.implicitWidth + 16 : 0
                implicitHeight: sysTray.implicitHeight + 8

                SysTray {
                    id: sysTray
                    anchors.centerIn: parent
                    // The tray and the indicators already sit in separate capsules;
                    // upstream's dot only made sense on a single flat surface.
                    showSeparator: false
                    invertSide: Config?.options.bar.bottom
                    opacity: sysTrayRevealer.reveal ? 1 : 0
                    Behavior on opacity {
                        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                    }

                    // Sized off the tray's own implicit content size, not the
                    // Layout.fillHeight-stretched item — anchoring to the full bar
                    // height puffed the capsule up into its neighbour.
                    StandaloneBackdrop {
                        anchors.centerIn: parent
                        width: sysTray.implicitWidth + 16
                        height: sysTray.implicitHeight + 8
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
            }

            // Weather
            Loader {
                Layout.leftMargin: 4
                active: Config.options.bar.weather.enable

                sourceComponent: BarGroup {
                    WeatherBar {}
                }
            }
        }
    }
}
