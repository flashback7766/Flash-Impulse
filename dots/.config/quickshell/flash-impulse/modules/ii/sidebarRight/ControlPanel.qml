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
    spacing: Impulse.sectionGap

    onAgendaOpenChanged: if (agendaOpen) {
        scroller.cancelFlick()
        scroller.contentY = scroller.originY
    }
    onEntranceChanged: if (entrance === 0) {
        agendaOpen = false
        scroller.contentY = 0
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: Impulse.gap
        transform: ImpulseEntrance { id: headerEntry; progress: root.entrance; delay: 0; distance: 7 }
        opacity: headerEntry.alpha
        ImpulseButton {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            implicitHeight: root.compact ? 58 : 48
            buttonRadius: Impulse.controlRadius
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
        required property int index
        transform: ImpulseEntrance { id: keyEntry; progress: root.entrance; delay: 0.10 + shortcut.index * 0.021 }
        opacity: (enabled ? 1 : 0.4) * keyEntry.alpha
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.preferredHeight: root.compact ? 58 : 40
        toggled: actionModel.toggled
        enabled: actionModel.available
        onClicked: actionModel.mainAction()
        Accessible.name: actionModel.name
        colBackgroundToggled: "transparent"
        colBackgroundHover: "transparent"
        colBackgroundToggledHover: "transparent"
        onHoveredChanged: if (hovered) keys.activeKey = shortcut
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
            scale: shortcut.toggled ? 1 : 0.05
            Behavior on scale { ImpulseMove { time: 250 } }
            opacity: shortcut.toggled ? 1 : 0
            color: Impulse.accent
            Behavior on opacity { ImpulseMove { time: 145 } }
            Rectangle {
                anchors.centerIn: parent
                width: 15
                height: 15
                radius: Impulse.controlRadius
                color: "transparent"
                border.width: 1
                border.color: Impulse.accent
                scale: 0.55 + 0.55 * parent.scale
                opacity: (1 - parent.scale) * 0.9
            }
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
        ScrollEdgeFade { target: scroller; color: Impulse.base }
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
                Layout.bottomMargin: Math.round(Impulse.gap * progress)
                shown: root.agendaOpen
                Loader {
                    width: parent.width
                    active: calendar.shown || calendar.progress > 0
                    sourceComponent: BottomWidgetGroup {
                        embedded: true
                        onCloseRequested: root.agendaOpen = false
                    }
                }
            }
            PanelConnections {
                transform: ImpulseEntrance { id: connectionsEntry; progress: root.entrance; delay: 0.055; distance: 12 }
                opacity: connectionsEntry.alpha
                Layout.fillWidth: true
                compact: root.compact
                entrance: root.entrance
            }
            Item {
                id: keys
                Layout.fillWidth: true
                Layout.topMargin: Impulse.gap
                implicitHeight: grid.implicitHeight
                property Item activeKey: null

                // Keep one highlight between adjacent controls. Re-entering the
                // row from elsewhere starts under the cursor, without a fly-in.
                Rectangle {
                    id: focusLight
                    x: keys.activeKey?.x ?? 0
                    y: keys.activeKey?.y ?? 0
                    width: keys.activeKey?.width ?? 0
                    height: keys.activeKey?.height ?? 0
                    radius: Impulse.controlRadius
                    opacity: keys.activeKey?.hovered && root.entrance === 1 ? 1 : 0
                    color: keys.activeKey?.toggled ? Impulse.warmTint : Impulse.surface
                    Behavior on x { enabled: focusLight.opacity > 0.05; ImpulseMove { time: 210 } }
                    Behavior on y { enabled: focusLight.opacity > 0.05; ImpulseMove { time: 210 } }
                    Behavior on opacity { ImpulseMove { time: 155 } }
                    Behavior on color { ColorAnimation { duration: Impulse.ms(170) } }
                }
                GridLayout {
                    id: grid
                    anchors.fill: parent
                    columns: root.compact ? 4 : 2
                    rowSpacing: Impulse.textGap
                    columnSpacing: Impulse.gap
                    MicToggle { id: mic; name: Translation.tr("Microphone"); available: !!Audio.source?.audio }
                    NightLightToggle { id: nightLight }
                    IdleInhibitorToggle { id: idle }
                    GameModeToggle { id: game }
                    Repeater {
                        model: Config.panelShortcuts.length
                        delegate: Shortcut {
                            readonly property string modelData: Config.panelShortcuts[index]
                            actionModel: ({mic, nightLight, idle, game})[modelData]
                            holdForMenu: true
                            altAction: modelData === "mic" ? () => root.mixerRequested(false)
                                : modelData === "nightLight" ? () => root.nightLightRequested() : null
                        }
                    }
                }
            }
            Rectangle {
                Layout.fillWidth: true
                Layout.topMargin: 10
                implicitHeight: 1
                color: Impulse.line
                opacity: Impulse.phase(root.entrance, 0.15, 0.58)
                // One short sweep connects the controls to the sliders.
                clip: true
                Rectangle {
                    readonly property real travel: Impulse.phase(root.entrance, 0.22, 1)
                    x: (1 - travel) * (parent.width + width) - width
                    width: parent.width * 0.48
                    height: 1
                    visible: travel > 0 && travel < 1 && Impulse.continuous
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: "transparent" }
                        GradientStop { position: 0.42; color: Qt.alpha(Impulse.accent, 0.65) }
                        GradientStop { position: 1; color: "transparent" }
                    }
                }
            }
            PanelSliders {
                transform: ImpulseEntrance { id: slidersEntry; progress: root.entrance; delay: 0.19; distance: 16 }
                opacity: slidersEntry.alpha
                Layout.topMargin: 10
                Layout.fillWidth: true
                compact: root.compact
                onMixerRequested: sink => root.mixerRequested(sink)
                onNightLightRequested: root.nightLightRequested()
            }
            ImpulseReveal {
                shown: !!media.player
                PanelPlayer {
                    id: media
                    width: parent.width
                    transform: ImpulseEntrance { id: playerEntry; progress: root.entrance; delay: 0.25; distance: 18 }
                    opacity: playerEntry.alpha
                }
                gap: 12
            }
            PanelNotifications {
                transform: ImpulseEntrance { id: feedEntry; progress: root.entrance; delay: 0.31; distance: 18 }
                opacity: feedEntry.alpha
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
        transform: ImpulseEntrance { id: footerEntry; progress: root.entrance; delay: 0.355; distance: 18 }
        opacity: footerEntry.alpha
        Layout.fillWidth: true
        spacing: Impulse.gap
        PowerProfilesToggle { id: power }
        DarkModeToggle { id: theme }
        PanelAction {
            toggled: true
            symbol: power.icon
            hint: power.tooltipText
            implicitWidth: 40
            implicitHeight: Impulse.rowHeight
            onClicked: power.mainAction()
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: Impulse.textGap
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
            implicitHeight: Impulse.controlHeight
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
