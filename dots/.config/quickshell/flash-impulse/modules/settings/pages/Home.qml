pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.settings

ContentPage {
    id: home
    signal navigate(string destination)
    forceWidth: true

    component Destination: ImpulseButton {
        id: link
        required property string label
        required property string symbol
        required property string destination
        Layout.fillWidth: true
        implicitHeight: 42
        Accessible.name: label
        onClicked: home.navigate(destination)
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 7
            spacing: 10
            MaterialSymbol { iconSize: 19; text: link.symbol; color: link.hovered ? Impulse.accent : Impulse.muted }
            ImpulseText { Layout.fillWidth: true; text: link.label; weight: 580 }
            MaterialSymbol {
                iconSize: 17
                text: "chevron_right"
                color: Impulse.muted
                transform: Translate { x: link.hovered ? 2 : 0; Behavior on x { ImpulseMove { time: 175 } } }
            }
        }
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 22
        Backdrop { Layout.preferredWidth: 5; Layout.minimumWidth: 295; Layout.fillHeight: true }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.preferredWidth: 4
            Layout.minimumWidth: 282
            spacing: 4
            ThemeChoices {}
            Rectangle { Layout.fillWidth: true; Layout.topMargin: 7; Layout.bottomMargin: 7; implicitHeight: 1; color: Impulse.line }
            Destination { destination: "style"; label: Translation.tr("Theme & color"); symbol: "palette" }
            Destination { destination: "wallpaper"; label: Translation.tr("Wallpaper"); symbol: "wallpaper" }
            Destination { destination: "sidebars"; label: Translation.tr("Sidebars"); symbol: "view_sidebar" }
        }
    }
    ContentSection {
        icon: "dashboard"
        title: Translation.tr("Desktop layout")
        GridLayout {
            Layout.fillWidth: true
            columns: width < 710 ? 1 : 2
            columnSpacing: 20
            rowSpacing: 13
            ColumnLayout {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                spacing: 8
                ImpulseText { text: Translation.tr("Position"); color: Impulse.muted; font.pixelSize: 13 }
                ConfigSelectionArray {
                    currentValue: (Config.options.bar.bottom ? 1 : 0) | (Config.options.bar.vertical ? 2 : 0)
                    onSelected: value => {
                        Config.options.bar.bottom = (value & 1) !== 0
                        Config.options.bar.vertical = (value & 2) !== 0
                    }
                    options: [
                        {displayName: Translation.tr("Top"), icon: "arrow_upward", value: 0},
                        {displayName: Translation.tr("Left"), icon: "arrow_back", value: 2},
                        {displayName: Translation.tr("Bottom"), icon: "arrow_downward", value: 1},
                        {displayName: Translation.tr("Right"), icon: "arrow_forward", value: 3}
                    ]
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                spacing: 8
                ImpulseText { text: Config.options.bar.vertical ? Translation.tr("Corner style") : Translation.tr("Horizontal bar"); color: Impulse.muted; font.pixelSize: 13 }
                ConfigSelectionArray {
                    visible: Config.options.bar.vertical
                    currentValue: Config.options.bar.cornerStyle
                    onSelected: value => Config.options.bar.cornerStyle = value
                    options: [
                        {displayName: Translation.tr("Hug"), value: 0},
                        {displayName: Translation.tr("Float"), value: 1},
                        {displayName: Translation.tr("Rect"), value: 2}
                    ]
                }
                ConfigSelectionArray {
                    visible: !Config.options.bar.vertical
                    currentValue: Config.options.bar.layout
                    onSelected: value => Config.options.bar.layout = value
                    options: [
                        {displayName: Translation.tr("Floating islands"), value: "floating"},
                        {displayName: Translation.tr("Continuous"), value: "unified"},
                        {displayName: Translation.tr("Classic"), value: "classic"}
                    ]
                }
            }
        }
        Destination { destination: "bar"; label: Translation.tr("Bar"); symbol: "tune" }
    }
    ContentSection {
        icon: "speed"
        title: Translation.tr("Performance")
        ConfigSwitch {
            buttonIcon: "speed"
            text: Translation.tr("Performance mode")
            enabled: !PerformanceMode.busy
            checked: PerformanceMode.enabled
            onCheckedChanged: if (checked !== PerformanceMode.enabled) PerformanceMode.setEnabled(checked)
            StyledToolTip { text: Translation.tr("Keeps the layout, shapes and colors, but uses cheaper blur, drops window shadows and shortens animations.") }
        }
        ConfigSwitch {
            buttonIcon: "gamepad"
            text: Translation.tr("Game mode")
            checked: GameMode.active
            onToggled: GameMode.requestManual(checked)
            StyledToolTip { text: GameMode.hint }
        }
        ImpulseText {
            Layout.fillWidth: true
            Layout.leftMargin: 10
            visible: GameMode.gameRunning
            wrapMode: Text.Wrap
            text: GameMode.hint
            color: Impulse.muted
        }
        ConfigSwitch {
            buttonIcon: "sports_esports"
            text: Translation.tr("Follow Feral GameMode")
            checked: Config.options.gameMode.followGamemoded
            onToggled: Config.options.gameMode.followGamemoded = checked
        }
        ConfigSwitch {
            buttonIcon: "desktop_windows"
            text: Translation.tr("Detect Steam game windows")
            checked: Config.options.desktop.steamGames
            onToggled: Config.options.desktop.steamGames = checked
        }
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Repeater {
            model: [
                {text: Translation.tr("Keybinds"), icon: "keyboard", url: ""},
                {text: Translation.tr("Documentation"), icon: "auto_stories", url: "https://github.com/flashback7766/Flash-Impulse#readme"},
                {text: Translation.tr("Report an issue"), icon: "north_east", url: "https://github.com/flashback7766/Flash-Impulse/issues"}
            ]
            delegate: ImpulseButton {
                id: help
                required property var modelData
                implicitHeight: 36
                implicitWidth: contents.implicitWidth + 20
                Accessible.name: modelData.text
                onClicked: modelData.url ? Qt.openUrlExternally(modelData.url)
                    : Quickshell.execDetached(["qs", "-p", Quickshell.shellPath(""), "ipc", "call", "cheatsheet", "toggle"])
                RowLayout {
                    id: contents
                    anchors.centerIn: parent
                    MaterialSymbol { iconSize: 17; text: help.modelData.icon; color: Impulse.muted }
                    ImpulseText { text: help.modelData.text; color: Impulse.muted; font.pixelSize: 13 }
                }
            }
        }
        Item { Layout.fillWidth: true }
    }
}
