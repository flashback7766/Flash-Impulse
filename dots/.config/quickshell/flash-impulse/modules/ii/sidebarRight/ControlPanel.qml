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
    readonly property string longDate: {
        const date = Qt.locale(Translation.languageCode).toString(DateTime.clock.date, "dddd, d MMMM")
        return date.charAt(0).toUpperCase() + date.slice(1)
    }
    property real entrance: 1
    property bool agendaOpen: false
    signal mixerRequested(bool sink)
    signal nightLightRequested()
    signal sessionRequested(real x, real y)
    spacing: 16

    onEntranceChanged: if (entrance === 0) {
        agendaOpen = false
        scroller.contentY = 0
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 7
        ImpulseButton {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            implicitHeight: root.compact ? 58 : 48
            buttonRadius: 7
            onClicked: root.agendaOpen = !root.agendaOpen
            StyledToolTip { text: Translation.tr("Calendar") }
            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: 4
                spacing: 1
                ImpulseText {
                    Layout.fillWidth: true
                    text: root.compact ? DateTime.time : root.longDate
                    font.pixelSize: root.compact ? 36 : 20
                    weight: root.compact ? 580 : 650
                    font.letterSpacing: root.compact ? -0.85 : -0.4
                    elide: Text.ElideRight
                }
                ImpulseText {
                    Layout.fillWidth: true
                    color: Impulse.muted
                    text: root.compact ? root.longDate : Battery.available
                        ? Translation.tr("Battery") + " " + Math.round(Battery.percentage * 100) + "%  ·  " + DateTime.time
                        : Translation.tr("Up %1").arg(DateTime.uptime)
                    elide: Text.ElideRight
                    font.pixelSize: root.compact ? 14 : 13
                }
            }
        }
        PanelAction {
            implicitWidth: root.compact ? 40 : 37
            implicitHeight: implicitWidth
            symbol: "edit"
            hint: Translation.tr("Desktop layout")
            onClicked: GlobalStates.layoutPickerOpen = true
        }
        PanelAction {
            implicitWidth: root.compact ? 40 : 37
            implicitHeight: implicitWidth
            symbol: "settings"
            hint: Translation.tr("Settings")
            onClicked: {
                GlobalStates.sidebarRightOpen = false
                Quickshell.execDetached(["qs", "-p", Quickshell.shellPath("settings.qml")])
            }
        }
        PanelAction {
            implicitWidth: root.compact ? 40 : 37
            implicitHeight: implicitWidth
            symbol: "power_settings_new"
            hint: Translation.tr("Session")
            ink: Impulse.dark ? "#ffc4bd" : "#893c36"
            colBackgroundHover: Impulse.dark ? "#46272a" : "#ffdad3"
            onClicked: {
                const pt = mapToItem(null, width / 2, height / 2)
                root.sessionRequested(pt.x, pt.y)
            }
        }
    }

    component Shortcut: ImpulseButton {
        id: shortcut
        required property QuickToggleModel actionModel
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.preferredHeight: root.compact ? 58 : 40
        toggled: actionModel.toggled
        enabled: actionModel.available
        onClicked: actionModel.mainAction()
        Accessible.name: actionModel.name
        colBackgroundToggled: "transparent"
        colBackgroundToggledHover: Impulse.surface
        StyledToolTip { text: shortcut.actionModel.tooltipText; delay: 450 }
        MaterialSymbol {
            x: root.compact ? (parent.width - width) / 2 : 10
            y: root.compact ? 6 : (parent.height - height) / 2
            iconSize: 21
            text: shortcut.actionModel.icon
            color: shortcut.toggled ? Impulse.accent : Impulse.muted
            Behavior on color { ColorAnimation { duration: Impulse.ms(145) } }
        }
        Rectangle {
            x: root.compact ? parent.width / 2 + 14 : parent.width - width - 9
            y: root.compact ? 10 : (parent.height - height) / 2
            width: 5
            height: 5
            radius: 3
            opacity: shortcut.toggled ? 1 : 0
            color: Impulse.accent
            Behavior on opacity { ImpulseMove { time: 145 } }
        }
        ImpulseText {
            x: root.compact ? 0 : 40
            y: root.compact ? 33 : (parent.height - height) / 2
            width: parent.width - (root.compact ? 0 : 61)
            text: !root.compact ? shortcut.actionModel.name
                : shortcut.actionModel === game ? Translation.tr("Game")
                : shortcut.actionModel === idle ? Translation.tr("Stay awake")
                : shortcut.actionModel.name
            weight: 590
            color: shortcut.toggled ? Impulse.ink : Impulse.muted
            font.pixelSize: root.compact ? 13 : 14
            horizontalAlignment: root.compact ? Text.AlignHCenter : Text.AlignLeft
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
            spacing: 0
            ImpulseReveal {
                id: calendar
                shown: root.agendaOpen
                Loader {
                    width: parent.width
                    active: calendar.shown || calendar.progress > 0
                    sourceComponent: BottomWidgetGroup {}
                }
            }
            PanelConnections {
                Layout.fillWidth: true
                compact: root.compact
                entrance: root.entrance
            }
            GridLayout {
                Layout.fillWidth: true
                Layout.topMargin: 9
                columns: root.compact ? 4 : 2
                rowSpacing: 2
                columnSpacing: 8
                MicToggle { id: mic; name: Translation.tr("Microphone"); available: !!Audio.source?.audio }
                NightLightToggle { id: nightLight }
                IdleInhibitorToggle { id: idle }
                GameModeToggle { id: game }
                Repeater {
                    model: Config.panelShortcuts.length
                    delegate: Shortcut {
                        required property int index
                        readonly property string modelData: Config.panelShortcuts[index]
                        actionModel: ({mic, nightLight, idle, game})[modelData]
                        altAction: modelData === "mic" ? () => root.mixerRequested(false)
                            : modelData === "nightLight" ? () => root.nightLightRequested() : null
                    }
                }
            }
            Rectangle {
                Layout.fillWidth: true
                Layout.topMargin: 10
                implicitHeight: 1
                color: Impulse.line
            }
            PanelSliders {
                Layout.topMargin: 10
                Layout.fillWidth: true
                compact: root.compact
                onMixerRequested: sink => root.mixerRequested(sink)
                onNightLightRequested: root.nightLightRequested()
            }
            ImpulseReveal {
                shown: !!media.player
                gap: 12
                PanelPlayer { id: media; width: parent.width }
            }
            PanelNotifications {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.topMargin: 16
                compact: root.compact
                entrance: root.entrance
            }
        }
    }
    Rectangle {
        visible: !root.compact
        implicitHeight: 1
        Layout.fillWidth: true
        color: Impulse.line
    }
    RowLayout {
        visible: !root.compact
        Layout.fillWidth: true
        spacing: 10
        PowerProfilesToggle { id: power }
        DarkModeToggle { id: theme }
        PanelAction {
            toggled: true
            symbol: power.icon
            hint: power.tooltipText
            implicitWidth: 40
            implicitHeight: 40
            onClicked: power.mainAction()
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            ImpulseText {
                Layout.fillWidth: true
                text: Translation.tr(power.statusText)
                weight: 650
            }
            ImpulseText {
                Layout.fillWidth: true
                font.pixelSize: 12
                color: Impulse.muted
                text: Battery.available ? (Battery.isPluggedIn ? Translation.tr("Plugged in") : Translation.tr("On battery")) : Translation.tr("Power Profile")
            }
        }
        ImpulseButton {
            implicitWidth: themeLabel.implicitWidth + 12
            implicitHeight: 36
            onClicked: theme.mainAction()
            RowLayout {
                id: themeLabel
                anchors.centerIn: parent
                MaterialSymbol { text: theme.toggled ? "light_mode" : "dark_mode"; iconSize: 18; color: Impulse.ink }
                ImpulseText {
                    text: theme.toggled ? Translation.tr("Light theme") : Translation.tr("Dark theme")
                    weight: 620
                    font.pixelSize: 13
                }
            }
        }
    }
}
