pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.common.widgets

ColumnLayout {
    id: root
    required property bool compact
    readonly property var options: Config.options.sidebar.quickSliders
    readonly property var monitor: Brightness.getMonitorForScreen(root.QsWindow.window?.screen)
    signal mixerRequested(bool sink)
    signal nightLightRequested()
    spacing: 4
    visible: options.enable && implicitHeight > 0

    component Level: RowLayout {
        id: level
        required property string icon
        required property string title
        required property real amount
        required property string actionIcon
        property color accent: Appearance.colors.colPrimary
        signal adjust(real amount)
        signal configure()
        signal toggle()
        Layout.fillWidth: true
        spacing: 7
        PanelAction {
            symbol: level.icon
            hint: level.title
            colBackground: "transparent"
            onClicked: level.toggle()
        }
        StyledSlider {
            Layout.fillWidth: true
            Layout.preferredHeight: root.compact ? 46 : 35
            configuration: root.compact ? StyledSlider.Configuration.M : StyledSlider.Configuration.XS
            highlightColor: level.accent
            handleColor: level.accent
            trackColor: Appearance.colors.colLayer2
            stopIndicatorValues: []
            value: level.amount
            Accessible.name: level.title
            onMoved: level.adjust(value)
        }
        StyledText {
            Layout.preferredWidth: 40
            horizontalAlignment: Text.AlignRight
            font.pixelSize: 13
            font.weight: Font.DemiBold
            text: Math.round(level.amount * 100) + "%"
        }
        PanelAction {
            symbol: level.actionIcon
            hint: level.title
            onClicked: level.configure()
        }
    }
    Level {
        visible: root.options.showVolume
        enabled: !!Audio.sink?.audio
        icon: Audio.sink?.audio?.muted ? "volume_off" : "volume_up"
        title: Translation.tr("Audio output")
        accent: Appearance.colors.colTertiary
        actionIcon: "headphones"
        amount: Audio.sink?.audio?.volume ?? 0
        onAdjust: v => { if (Audio.sink?.audio) Audio.sink.audio.volume = v }
        onToggle: Audio.toggleMute()
        onConfigure: root.mixerRequested(true)
    }
    Level {
        visible: root.options.showBrightness
        enabled: !!root.monitor
        icon: "light_mode"
        title: Translation.tr("Brightness")
        actionIcon: "bedtime"
        amount: root.monitor?.brightness ?? 0
        onAdjust: v => root.monitor?.setBrightness(v)
        onToggle: Hyprsunset.toggleTemperature()
        onConfigure: root.nightLightRequested()
    }
    Level {
        visible: root.options.showMic
        enabled: !!Audio.source?.audio
        icon: Audio.source?.audio?.muted ? "mic_off" : "mic"
        title: Translation.tr("Audio input")
        actionIcon: "tune"
        amount: Audio.source?.audio?.volume ?? 0
        onAdjust: v => { if (Audio.source?.audio) Audio.source.audio.volume = v }
        onToggle: Audio.toggleMicMute()
        onConfigure: root.mixerRequested(false)
    }
}
