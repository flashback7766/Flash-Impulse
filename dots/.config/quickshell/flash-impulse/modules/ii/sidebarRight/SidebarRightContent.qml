import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Hyprland

import qs.modules.ii.sidebarRight.quickToggles
import qs.modules.ii.sidebarRight.quickToggles.classicStyle

import qs.modules.ii.sidebarRight.bluetoothDevices
import qs.modules.ii.sidebarRight.nightLight
import qs.modules.ii.sidebarRight.volumeMixer
import qs.modules.ii.sidebarRight.wifiNetworks

Item {
    id: root
    property real entrance: 1
    property int sidebarWidth: Appearance.sizes.sidebarWidth
    readonly property bool modern: ["compact", "full"].includes(Config.options.sidebar.layout)
    readonly property real preferredHeight: {
        const dialog = root.modalVisible
        return Math.max(nightDialog.active ? 728 : dialog ? 628 : GlobalStates.layoutPickerOpen ? 510 : 450,
            (body.item?.implicitHeight ?? 0) + sidebarPadding * 2)
    }
    property int sidebarPadding: modern ? Impulse.panelInset : Impulse.controlInset
    property string settingsQmlPath: Quickshell.shellPath("settings.qml")
    property bool showAudioOutputDialog: false
    property bool showAudioInputDialog: false
    property bool showBluetoothDialog: false
    property bool showNightLightDialog: false
    property bool showWifiDialog: false
    property bool editMode: false
    readonly property bool modalVisible: outputDialog.active || inputDialog.active ||
        bluetoothDialog.active || nightDialog.active || wifiDialog.active

    Connections {
        target: GlobalStates
        function onSidebarRightOpenChanged() {
            if (!GlobalStates.sidebarRightOpen) {
                root.showNightLightDialog = false;
                root.showWifiDialog = false;
                root.showBluetoothDialog = false;
                root.showAudioOutputDialog = false;
                root.showAudioInputDialog = false;
            }
        }
    }

    implicitHeight: sidebarRightBackground.implicitHeight
    implicitWidth: sidebarRightBackground.implicitWidth

    StyledRectangularShadow {
        target: sidebarRightBackground
        // The compact surface changes height during a reveal. Caching it
        // would allocate a differently sized texture for each frame.
        cached: !root.modern
    }
    Rectangle {
        id: sidebarRightBackground

        anchors.fill: parent
        implicitHeight: parent.height - Appearance.sizes.hyprlandGapsOut * 2
        implicitWidth: sidebarWidth - Appearance.sizes.hyprlandGapsOut * 2
        color: root.modern ? Impulse.base : Appearance.colors.colLayer0
        border.width: 1
        border.color: Impulse.line
        radius: Impulse.panelRadius

        Loader {
            id: body
            enabled: !root.modalVisible && !pickerLayer.active
            anchors.fill: parent
            anchors.margins: root.sidebarPadding
            sourceComponent: root.modern ? dashboard : classic
        }
        Component {
            id: dashboard
            ControlPanel {
                entrance: root.entrance
                onMixerRequested: sink => {
                    if (sink) root.showAudioOutputDialog = true
                    else root.showAudioInputDialog = true
                }
                onNightLightRequested: root.showNightLightDialog = true
                onSessionRequested: (x, y) => GlobalStates.openSessionFrom((root.QsWindow.window?.screen?.width ?? 0) - root.sidebarWidth + x, y)
            }
        }
        Component {
            id: classic
            ColumnLayout {
                spacing: sidebarPadding

                SystemButtonRow {
                    Layout.fillHeight: false
                    Layout.fillWidth: true
                    // Layout.margins: 10
                    Layout.topMargin: 5
                    Layout.bottomMargin: 0
                }

                Loader {
                    id: slidersLoader
                    Layout.fillWidth: true
                    visible: active
                    active: {
                        const configQuickSliders = Config.options.sidebar.quickSliders
                        if (!configQuickSliders.enable) return false
                        if (!configQuickSliders.showMic && !configQuickSliders.showVolume && !configQuickSliders.showBrightness) return false;
                        return true;
                    }
                    sourceComponent: QuickSliders {}
                }

                LoaderedQuickPanelImplementation {
                    styleName: "classic"
                    sourceComponent: ClassicQuickPanel {}
                }

                LoaderedQuickPanelImplementation {
                    styleName: "android"
                    sourceComponent: AndroidQuickPanel {
                        editMode: root.editMode
                    }
                }

                CenterWidgetGroup {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.fillHeight: true
                    Layout.fillWidth: true
                }

                BottomWidgetGroup {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.fillHeight: false
                    Layout.fillWidth: true
                    Layout.preferredHeight: implicitHeight
                }
            }
        }
    }

    Loader {
        anchors.fill: parent
        id: pickerLayer
        property real progress: GlobalStates.layoutPickerOpen ? 1 : 0
        Behavior on progress { ImpulseMove { time: GlobalStates.layoutPickerOpen ? 295 : 155 } }
        active: GlobalStates.layoutPickerOpen || progress > 0
        enabled: GlobalStates.layoutPickerOpen && !root.modalVisible
        opacity: progress
        sourceComponent: Rectangle {
            color: Appearance.colors.colScrim
            radius: sidebarRightBackground.radius
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                onWheel: event => event.accepted = true
                onClicked: GlobalStates.layoutPickerOpen = false
            }
            Rectangle {
                anchors { top: parent.top; left: parent.left; right: parent.right; margins: Impulse.controlInset }
                implicitHeight: picker.implicitHeight + 2 * Impulse.panelInset
                transform: Translate { y: (pickerLayer.progress - 1) * 14 }
                color: Impulse.base
                border.width: 1
                border.color: Impulse.line
                radius: Impulse.cardRadius
                MouseArea { anchors.fill: parent }
                ColumnLayout {
                    id: picker
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: Impulse.panelInset }
                    LayoutPicker { Layout.fillWidth: true }
                    ImpulseButton {
                        Layout.alignment: Qt.AlignRight
                        Layout.topMargin: 8
                        implicitWidth: done.implicitWidth + 38
                        implicitHeight: Impulse.controlHeight
                        colBackground: Impulse.warm
                        colBackgroundHover: Qt.lighter(Impulse.warm, 1.07)
                        buttonRadius: Impulse.controlRadius
                        ImpulseText {
                            id: done
                            anchors.centerIn: parent
                            weight: 650
                            color: Impulse.warmInk
                            text: Translation.tr("Done")
                        }
                        onClicked: GlobalStates.layoutPickerOpen = false
                    }
                }
            }
        }
    }

    ToggleDialog {
        id: outputDialog
        shownPropertyString: "showAudioOutputDialog"
        dialog: VolumeDialog {
            isSink: true
        }
    }

    ToggleDialog {
        id: inputDialog
        shownPropertyString: "showAudioInputDialog"
        dialog: VolumeDialog {
            isSink: false
        }
    }

    ToggleDialog {
        id: bluetoothDialog
        shownPropertyString: "showBluetoothDialog"
        dialog: BluetoothDialog {}
        onShownChanged: {
            if (!shown) {
                if (Bluetooth.defaultAdapter) Bluetooth.defaultAdapter.discovering = false;
            } else if (Bluetooth.defaultAdapter) {
                Bluetooth.defaultAdapter.enabled = true;
                Bluetooth.defaultAdapter.discovering = true;
            }
        }
    }

    ToggleDialog {
        id: nightDialog
        shownPropertyString: "showNightLightDialog"
        dialog: NightLightDialog {}
    }

    ToggleDialog {
        id: wifiDialog
        shownPropertyString: "showWifiDialog"
        dialog: WifiDialog {}
        onShownChanged: {
            if (!shown) return;
            Network.enableWifi();
            Network.rescanWifi();
        }
    }

    component ToggleDialog: Loader {
        id: toggleDialogLoader
        required property string shownPropertyString
        property alias dialog: toggleDialogLoader.sourceComponent
        readonly property bool shown: root[shownPropertyString]
        anchors.fill: parent

        property bool closing: false
        active: shown || closing
        focus: shown
        function releaseWhenHidden() {
            if (!shown && !item?.visible) closing = false
        }
        onLoaded: {
            item.constrained = true
            item.show = true
            item.forceActiveFocus()
        }
        Connections {
            target: toggleDialogLoader
            function onShownChanged() {
                if (toggleDialogLoader.shown) {
                    toggleDialogLoader.closing = true
                    if (toggleDialogLoader.item) {
                        toggleDialogLoader.item.show = true
                        toggleDialogLoader.item.forceActiveFocus()
                    }
                } else if (toggleDialogLoader.item) {
                    toggleDialogLoader.item.show = false
                    toggleDialogLoader.releaseWhenHidden()
                }
            }
        }
        Connections {
            target: toggleDialogLoader.item
            function onVisibleChanged() { Qt.callLater(toggleDialogLoader.releaseWhenHidden) }
            function onDismiss() {
                root[toggleDialogLoader.shownPropertyString] = false
            }
        }
    }

    component LoaderedQuickPanelImplementation: Loader {
        id: quickPanelImplLoader
        required property string styleName
        Layout.alignment: item?.Layout.alignment ?? Qt.AlignHCenter
        Layout.fillWidth: item?.Layout.fillWidth ?? false
        visible: active
        active: Config.options.sidebar.quickToggles.style === styleName
        Connections {
            target: quickPanelImplLoader.item
            function onOpenAudioOutputDialog() {
                root.showAudioOutputDialog = true;
            }
            function onOpenAudioInputDialog() {
                root.showAudioInputDialog = true;
            }
            function onOpenBluetoothDialog() {
                root.showBluetoothDialog = true;
            }
            function onOpenNightLightDialog() {
                root.showNightLightDialog = true;
            }
            function onOpenWifiDialog() {
                root.showWifiDialog = true;
            }
        }
    }

    component SystemButtonRow: Item {
        implicitHeight: Math.max(uptimeContainer.implicitHeight, systemButtonsRow.implicitHeight)

        Rectangle {
            id: uptimeContainer
            anchors {
                top: parent.top
                bottom: parent.bottom
                left: parent.left
            }
            color: Appearance.colors.colLayer1
            radius: Impulse.cardRadius
            implicitWidth: uptimeRow.implicitWidth + 24
            implicitHeight: uptimeRow.implicitHeight + 8
            
            Row {
                id: uptimeRow
                anchors.centerIn: parent
                spacing: Impulse.gap
                CustomIcon {
                    id: distroIcon
                    anchors.verticalCenter: parent.verticalCenter
                    width: 25
                    height: 25
                    source: SystemInfo.distroIcon
                    colorize: true
                    color: Appearance.colors.colOnLayer0
                }
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    font.pixelSize: Appearance.font.pixelSize.normal
                    color: Appearance.colors.colOnLayer0
                    text: Translation.tr("Up %1").arg(DateTime.uptime)
                    textFormat: Text.MarkdownText
                }
            }
        }

        ButtonGroup {
            id: systemButtonsRow
            anchors {
                top: parent.top
                bottom: parent.bottom
                right: parent.right
            }
            color: Appearance.colors.colLayer1
            padding: Impulse.tightGap

            QuickToggleButton {
                toggled: root.editMode
                visible: Config.options.sidebar.quickToggles.style === "android"
                buttonIcon: "edit"
                onClicked: root.editMode = !root.editMode
                StyledToolTip {
                    text: Translation.tr("Edit quick toggles") + (root.editMode ? Translation.tr("\nLMB to enable/disable\nRMB to toggle size\nScroll to swap position") : "")
                }
            }
            QuickToggleButton {
                toggled: false
                buttonIcon: "restart_alt"
                onClicked: {
                    Quickshell.execDetached(["hyprctl", "reload"])
                    Quickshell.reload(true);
                }
                StyledToolTip {
                    text: Translation.tr("Reload Hyprland & Quickshell")
                }
            }
            QuickToggleButton {
                toggled: false
                buttonIcon: "settings"
                onClicked: {
                    GlobalStates.sidebarRightOpen = false;
                    Quickshell.execDetached(["qs", "-p", root.settingsQmlPath]);
                }
                StyledToolTip {
                    text: Translation.tr("Settings")
                }
            }
            QuickToggleButton {
                id: sessionButton
                toggled: false
                buttonIcon: "power_settings_new"
                onClicked: {
                    // Hand the session menu this button's position so it can
                    // grow out of the thing that was pressed rather than out of
                    // the middle of the screen. mapToItem(null, …) gives the
                    // position inside this layer surface; the surface is
                    // anchored to the top-right, so its own screen offset is the
                    // one term that has to be added.
                    const local = sessionButton.mapToItem(null, sessionButton.width / 2, sessionButton.height / 2);
                    const screenWidth = root.QsWindow.window?.screen?.width ?? 0;
                    GlobalStates.openSessionFrom(screenWidth - root.sidebarWidth + local.x, local.y);
                }
                StyledToolTip {
                    text: Translation.tr("Session")
                }
            }
        }
    }
}
