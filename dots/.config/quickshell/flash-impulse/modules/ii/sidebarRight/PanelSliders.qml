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
        spacing: Impulse.gap
        PanelAction {
            symbol: level.icon
            hint: level.title
            ink: level.enabled ? Impulse.ink : Impulse.muted
            onClicked: level.toggle()
        }
        Slider {
            id: slider
            Layout.fillWidth: true
            implicitHeight: Impulse.controlHeight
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
            property real wake: displayed
            Behavior on wake {
                enabled: slider.visible && Impulse.continuous
                SmoothedAnimation { duration: Impulse.ms(235); velocity: -1; reversingMode: SmoothedAnimation.Immediate }
            }
            readonly property real travel: Math.min(1, Math.abs(wake - displayed) * 7)
            property real emphasis: pressed ? 1 : hovered ? 0.55 : 0
            Behavior on emphasis { ImpulseMove { time: 210 } }
            background: Rectangle {
                x: 5
                y: (slider.height - height) / 2
                width: slider.width - 10
                height: 4 + 2 * slider.emphasis
                radius: height / 2
                color: Impulse.field
                Rectangle {
                    width: slider.displayed * parent.width
                    height: parent.height
                    radius: parent.radius
                    color: Impulse.accent
                }
                Rectangle {
                    x: Math.min(slider.displayed, slider.wake) * parent.width
                    width: Math.abs(slider.wake - slider.displayed) * parent.width
                    height: parent.height
                    radius: parent.radius
                    color: slider.wake > slider.displayed ? Impulse.accent : Impulse.ink
                    opacity: slider.travel * 0.34
                }
            }
            handle: Rectangle {
                x: slider.displayed * (slider.width - width)
                y: (slider.height - height) / 2
                width: 10
                height: 10
                radius: Impulse.smallRadius
                color: slider.hovered || slider.pressed ? Impulse.ink : Impulse.accent
                Behavior on color { ColorAnimation { duration: Impulse.ms(115) } }
                Rectangle {
                    anchors.centerIn: parent
                    color: Qt.alpha(Impulse.accent, 0.18)
                    width: 12 + 14 * slider.emphasis + 6 * slider.travel
                    height: width
                    radius: width / 2
                    opacity: Math.max(slider.emphasis, slider.travel * 0.72)
                }
            }
        }
        ImpulseText {
            Layout.preferredWidth: 49
            horizontalAlignment: Text.AlignRight
            text: Math.round(100 * (level.amount > 1 ? level.amount : slider.mirrored ? 1 - slider.displayed : slider.displayed)) + "%"
            color: slider.pressed ? Impulse.accent : Impulse.ink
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
