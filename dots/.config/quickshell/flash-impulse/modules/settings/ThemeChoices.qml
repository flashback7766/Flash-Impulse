pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.common.widgets

RowLayout {
    component Mode: ImpulseButton {
        id: option
        required property string mode
        required property string symbol
        required property string label
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: Impulse.controlHeight
        toggled: mode === "auto" ? Config.options.appearance.autoTheme.enable
            : !Config.options.appearance.autoTheme.enable && Impulse.dark === (mode === "dark")
        Accessible.name: label
        onClicked: {
            Config.options.appearance.autoTheme.enable = mode === "auto"
            if (mode !== "auto") ThemeTransition.requestMode(mode, -1, -1)
        }
        RowLayout {
            anchors.centerIn: parent
            spacing: Impulse.iconGap
            MaterialSymbol { iconSize: 17; text: option.symbol; color: option.toggled ? Impulse.accent : Impulse.muted }
            ImpulseText { text: option.label; font.pixelSize: 13; weight: 615; color: option.toggled ? Impulse.accent : Impulse.ink }
        }
    }
    Layout.fillWidth: true
    spacing: Impulse.tightGap
    Mode { mode: "light"; symbol: "light_mode"; label: Translation.tr("Light") }
    Mode { mode: "dark"; symbol: "dark_mode"; label: Translation.tr("Dark") }
    Mode { mode: "auto"; symbol: "routine"; label: Translation.tr("Auto") }
}
