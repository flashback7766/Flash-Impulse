pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.modules.common
import qs.modules.common.models.quickToggles
import qs.modules.common.widgets
import qs.services

ColumnLayout {
    id: root
    readonly property bool compact: Config.options.sidebar.layout === "compact"
    property bool agendaOpen: false
    property bool more: false
    signal mixerRequested(bool sink)
    signal nightLightRequested()
    signal sessionRequested(real x, real y)
    spacing: 12

    Connections {
        target: GlobalStates
        function onSidebarRightOpenChanged() {
            if (!GlobalStates.sidebarRightOpen) {
                root.agendaOpen = false
                root.more = false
                scroller.contentY = 0
            }
        }
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 7
        RippleButton {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            implicitHeight: 52
            buttonRadius: 15
            onClicked: root.agendaOpen = !root.agendaOpen
            StyledToolTip { text: Translation.tr("Calendar") }
            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: 4
                spacing: 1
                StyledText {
                    Layout.fillWidth: true
                    text: root.compact ? DateTime.time : DateTime.collapsedCalendarFormat
                    font.pixelSize: root.compact ? 29 : 20
                    font.weight: Font.Bold
                    elide: Text.ElideRight
                }
                StyledText {
                    Layout.fillWidth: true
                    color: Appearance.colors.colSubtext
                    text: root.compact ? DateTime.collapsedCalendarFormat : Battery.available
                        ? Translation.tr("Battery") + " " + Math.round(Battery.percentage * 100) + "%  ·  " + DateTime.time
                        : Translation.tr("Up %1").arg(DateTime.uptime)
                    elide: Text.ElideRight
                    font.pixelSize: 13
                }
            }
        }
        PanelAction {
            symbol: "dashboard"
            hint: Translation.tr("Desktop layout")
            onClicked: GlobalStates.layoutPickerOpen = true
        }
        PanelAction {
            symbol: "settings"
            hint: Translation.tr("Settings")
            onClicked: {
                GlobalStates.sidebarRightOpen = false
                Quickshell.execDetached(["qs", "-p", Quickshell.shellPath("settings.qml")])
            }
        }
        PanelAction {
            symbol: "power_settings_new"
            hint: Translation.tr("Session")
            ink: Appearance.m3colors.m3error
            onClicked: {
                const pt = mapToItem(null, width / 2, height / 2)
                root.sessionRequested(pt.x, pt.y)
            }
        }
    }

    component Shortcut: RippleButton {
        id: shortcut
        required property QuickToggleModel actionModel
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.preferredHeight: root.compact ? 62 : 44
        toggled: actionModel.toggled
        enabled: actionModel.available
        onClicked: actionModel.mainAction()
        colBackground: Appearance.colors.colLayer1
        colBackgroundToggled: Appearance.colors.colPrimaryContainer
        colBackgroundToggledHover: Appearance.colors.colPrimaryContainerHover
        buttonRadius: 18
        Accessible.name: actionModel.name
        StyledToolTip { text: shortcut.actionModel.tooltipText }
        GridLayout {
            anchors.fill: parent
            anchors.leftMargin: root.compact ? 4 : 12
            anchors.rightMargin: anchors.leftMargin
            anchors.topMargin: root.compact ? 6 : 0
            anchors.bottomMargin: anchors.topMargin
            columns: root.compact ? 1 : 2
            rowSpacing: 1
            columnSpacing: 8
            MaterialSymbol {
                Layout.alignment: Qt.AlignCenter
                iconSize: 21
                text: shortcut.actionModel.icon
                color: caption.color
                fill: shortcut.toggled ? 1 : 0
            }
            StyledText {
                id: caption
                Layout.fillWidth: true
                text: shortcut.actionModel.name
                color: shortcut.toggled ? Appearance.colors.colOnPrimaryContainer : Appearance.colors.colOnLayer1
                font.pixelSize: root.compact ? 12 : 14
                horizontalAlignment: root.compact ? Text.AlignHCenter : Text.AlignLeft
                elide: Text.ElideRight
            }
        }
    }

    Flickable {
        id: scroller
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 0
        implicitHeight: controls.implicitHeight
        contentWidth: width
        contentHeight: controls.height
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        ColumnLayout {
            id: controls
            width: scroller.width
            height: Math.max(implicitHeight, scroller.height)
            spacing: 11
            Loader {
                Layout.fillWidth: true
                active: root.agendaOpen
                visible: active
                sourceComponent: BottomWidgetGroup {}
            }
            PanelConnections {
                Layout.fillWidth: true
                compact: root.compact
            }
            GridLayout {
                Layout.fillWidth: true
                columns: root.compact ? 4 : 2
                rowSpacing: 7
                columnSpacing: 7
                MicToggle { id: mic; name: Translation.tr("Microphone"); available: !!Audio.source?.audio }
                NightLightToggle { id: nightLight }
                IdleInhibitorToggle { id: idle }
                GameModeToggle { id: game }
                Repeater {
                    model: Config.panelShortcuts
                    delegate: Shortcut {
                        required property string modelData
                        actionModel: ({mic, nightLight, idle, game})[modelData]
                        altAction: modelData === "mic" ? () => root.mixerRequested(false)
                            : modelData === "nightLight" ? () => root.nightLightRequested() : null
                    }
                }
            }
            PanelSliders {
                Layout.fillWidth: true
                compact: root.compact
                onMixerRequested: sink => root.mixerRequested(sink)
                onNightLightRequested: root.nightLightRequested()
            }
            PanelPlayer { Layout.fillWidth: true }
            RowLayout {
                Layout.fillWidth: true
                StyledText {
                    Layout.fillWidth: true
                    text: Translation.tr("%1 notifications").arg(Notifications.list.length)
                    font.pixelSize: 16
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                PanelAction {
                    symbol: "notifications_paused"
                    hint: Translation.tr("Do not disturb")
                    toggled: Notifications.silent
                    onClicked: Notifications.silent = !Notifications.silent
                }
                PanelAction {
                    symbol: "delete_sweep"
                    hint: Translation.tr("Clear all")
                    enabled: Notifications.list.length > 0
                    onClicked: Notifications.discardAllNotifications()
                }
                PanelAction {
                    visible: root.compact && Notifications.list.length > 1
                    symbol: root.more ? "expand_less" : "expand_more"
                    hint: Translation.tr("Notifications")
                    onClicked: root.more = !root.more
                }
            }
            NotificationListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: root.compact ? (root.more ? 320 : 108) : 160
                Layout.preferredHeight: Layout.minimumHeight
                clip: true
                StyledText {
                    visible: Notifications.list.length === 0
                    anchors.centerIn: parent
                    text: Translation.tr("No notifications")
                    color: Appearance.colors.colSubtext
                }
            }
        }
    }
    RowLayout {
        visible: !root.compact
        Layout.fillWidth: true
        Shortcut {
            actionModel: PowerProfilesToggle {
                name: Translation.tr(statusText)
            }
        }
        Shortcut {
            actionModel: DarkModeToggle {
                name: toggled ? Translation.tr("Light theme") : Translation.tr("Dark theme")
                icon: toggled ? "light_mode" : "dark_mode"
            }
        }
    }
}
