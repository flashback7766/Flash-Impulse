pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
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
    spacing: compact ? 3 : 1
    visible: options.enable && implicitHeight > 0

    component Level: RowLayout {
        id: level
        required property string icon
        required property string title
        required property real amount
        required property string actionIcon
        signal adjust(real amount)
        signal configure()
        signal toggle()
        Layout.fillWidth: true
        spacing: 9
        PanelAction {
            symbol: level.icon
            hint: level.title
            ink: level.enabled ? Impulse.ink : Impulse.muted
            onClicked: level.toggle()
        }
        Slider {
            id: slider
            Layout.fillWidth: true
            implicitHeight: 36
            padding: 0
            hoverEnabled: true
            Accessible.name: level.title
            value: level.amount
            onMoved: level.adjust(value)

            // Fixed columns for the glyph, value and mixer. The thumb can
            // traverse the entire range without crossing any of the labels.
            property real displayed: visualPosition
            Behavior on displayed {
                enabled: !slider.pressed && slider.visible && Impulse.motion
                SmoothedAnimation { duration: Impulse.ms(135); velocity: -1; reversingMode: SmoothedAnimation.Immediate }
            }
            background: Rectangle {
                x: 5
                y: (slider.height - height) / 2
                width: slider.width - 10
                height: 4
                radius: 2
                color: Impulse.field
                Rectangle {
                    width: slider.displayed * parent.width
                    height: parent.height
                    radius: 2
                    color: Impulse.accent
                }
            }
            handle: Rectangle {
                x: slider.displayed * (slider.width - width)
                y: (slider.height - height) / 2
                width: 10
                height: 10
                radius: 5
                color: slider.hovered || slider.pressed ? Impulse.ink : Impulse.accent
                Behavior on color { ColorAnimation { duration: Impulse.ms(115) } }
                Rectangle {
                    anchors.centerIn: parent
                    color: Qt.alpha(Impulse.accent, 0.18)
                    width: 22
                    height: 22
                    radius: 11
                    opacity: slider.pressed ? 1 : slider.hovered ? 0.55 : 0
                    Behavior on opacity { ImpulseMove { time: 120 } }
                }
            }
        }
        ImpulseText {
            Layout.preferredWidth: 49
            horizontalAlignment: Text.AlignRight
            text: Math.round(level.amount * 100) + "%"
            font.features: ({ "tnum": 1 })
            font.pixelSize: 13
            weight: 560
        }
        PanelAction {
            ink: Impulse.muted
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
