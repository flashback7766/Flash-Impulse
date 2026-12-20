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
    onCompactChanged: if (entrance === 1 && Impulse.motion) rearrange.restart()
    ImpulseMove { id: rearrange; target: root; property: "opacity"; from: 0.4; to: 1; time: 310 }
    property bool agendaOpen: false
    signal mixerRequested(bool sink)
    signal nightLightRequested()
    signal sessionRequested(real x, real y)
    spacing: compact ? 17 : 16

    onEntranceChanged: if (entrance === 0) {
        agendaOpen = false
        scroller.contentY = 0
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 7
        opacity: Impulse.stagger(root.entrance, 0)
        transform: Translate { y: (1 - Impulse.stagger(root.entrance, 0)) * 9 }
        RippleButton {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            implicitHeight: root.compact ? 58 : 48
            buttonRadius: 15
            onClicked: root.agendaOpen = !root.agendaOpen
            StyledToolTip { text: Translation.tr("Calendar") }
            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: 4
                spacing: 1
                ImpulseText {
                    Layout.fillWidth: true
                    roll: true
                    text: root.compact ? DateTime.time : root.longDate
                    font.pixelSize: root.compact ? 32 : 20
                    weight: root.compact ? 645 : 680
                    font.letterSpacing: root.compact ? -0.85 : -0.4
                    elide: Text.ElideRight
                }
                ImpulseText {
                    Layout.fillWidth: true
                    color: Impulse.muted
                    roll: true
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
            buttonRadius: width / 2
            symbol: "edit"
            hint: Translation.tr("Desktop layout")
            onClicked: GlobalStates.layoutPickerOpen = true
        }
        PanelAction {
            implicitWidth: root.compact ? 40 : 37
            implicitHeight: implicitWidth
            buttonRadius: width / 2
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
            buttonRadius: width / 2
            symbol: "power_settings_new"
            hint: Translation.tr("Session")
            ink: Impulse.dark ? "#ffc4bd" : "#893c36"
            colBackground: Impulse.dark ? "#512f30" : "#ffdad3"
            onClicked: {
                const pt = mapToItem(null, width / 2, height / 2)
                root.sessionRequested(pt.x, pt.y)
            }
        }
    }

    component Shortcut: RippleButton {
        id: shortcut
        required property QuickToggleModel actionModel
        property bool ready: false
        Component.onCompleted: ready = true
        onActionModelChanged: if (ready) iconPop.play()
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.preferredHeight: root.compact ? 69 : 43
        toggled: actionModel.toggled
        onToggledChanged: iconPop.play()
        enabled: actionModel.available
        onClicked: actionModel.mainAction()
        buttonColor: "transparent"
        rippleEnabled: false
        buttonRadius: 18
        Accessible.name: actionModel.name
        StyledToolTip { text: shortcut.actionModel.tooltipText; delay: 450 }
        Rectangle {
            width: parent.width
            height: root.compact ? 49 : 43
            radius: root.compact ? (shortcut.toggled ? 16 : 25) : 17
            color: shortcut.toggled ? Impulse.warmTint : shortcut.hovered ? Impulse.field : Impulse.surface
            border.width: shortcut.hovered && shortcut.toggled ? 1 : 0
            border.color: Impulse.accent
            Behavior on radius { ImpulseMove {} }
            Behavior on color { ColorAnimation { duration: Impulse.ms(165) } }
            MaterialSymbol {
                id: shortcutIcon
                transform: ImpulsePop { id: iconPop; item: shortcutIcon; hovered: shortcut.hovered; strength: 0.22 }
                Behavior on color { ColorAnimation { duration: Impulse.ms(165) } }
                x: root.compact ? (parent.width - width) / 2 : 13
                anchors.verticalCenter: parent.verticalCenter
                iconSize: 21
                text: shortcut.actionModel.icon
                color: shortcut.toggled ? Impulse.accent : Impulse.ink
                fill: shortcut.toggled ? 1 : 0
            }
            Rectangle {
                visible: !root.compact
                anchors.right: parent.right
                anchors.rightMargin: 13
                anchors.verticalCenter: parent.verticalCenter
                scale: shortcut.toggled ? 1 : 0.75
                Behavior on scale { ImpulseMove { easing.type: Easing.OutBack } }
                width: 7
                height: 7
                radius: 4
                color: shortcut.toggled ? Impulse.accent : Qt.alpha(Impulse.muted, 0.4)
            }
        }
        ImpulseText {
            x: root.compact ? 0 : 43
            y: root.compact ? 54 : (parent.height - height) / 2
            width: parent.width - (root.compact ? 0 : 68)
            text: !root.compact ? shortcut.actionModel.name
                : shortcut.actionModel === game ? Translation.tr("Game")
                : shortcut.actionModel === idle ? Translation.tr("Stay awake")
                : shortcut.actionModel.name
            weight: 590
            color: shortcut.toggled ? (root.compact ? Impulse.ink : Impulse.accent) : root.compact ? Impulse.muted : Impulse.ink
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
                opacity: Impulse.stagger(root.entrance, 0.12)
                transform: Translate { y: (1 - Impulse.stagger(root.entrance, 0.12)) * 15 }
                Layout.fillWidth: true
                compact: root.compact
                entrance: root.entrance
            }
            GridLayout {
                opacity: Impulse.stagger(root.entrance, 0.23)
                transform: Translate { y: (1 - Impulse.stagger(root.entrance, 0.23)) * 19 }
                Layout.fillWidth: true
                Layout.topMargin: root.compact ? 11 : 9
                columns: root.compact ? 4 : 2
                rowSpacing: 8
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
            PanelSliders {
                opacity: Impulse.stagger(root.entrance, 0.32)
                transform: Translate { y: (1 - Impulse.stagger(root.entrance, 0.32)) * 21 }
                Layout.topMargin: 19
                Layout.fillWidth: true
                compact: root.compact
                onMixerRequested: sink => root.mixerRequested(sink)
                onNightLightRequested: root.nightLightRequested()
            }
            ImpulseReveal {
                shown: !!media.player
                opacity: Math.min(1, progress * 1.5) * Impulse.stagger(root.entrance, 0.41)
                transform: Translate { y: (1 - Impulse.stagger(root.entrance, 0.41)) * 24 }
                gap: 18
                PanelPlayer { id: media; width: parent.width }
            }
            PanelNotifications {
                opacity: Impulse.stagger(root.entrance, 0.5)
                transform: Translate { y: (1 - Impulse.stagger(root.entrance, 0.5)) * 26 }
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
        opacity: Impulse.stagger(root.entrance, 0.54)
        transform: Translate { y: (1 - Impulse.stagger(root.entrance, 0.54)) * 20 }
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
            buttonRadius: 20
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
        RippleButton {
            implicitWidth: themeLabel.implicitWidth + 12
            implicitHeight: 36
            buttonRadius: 16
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
