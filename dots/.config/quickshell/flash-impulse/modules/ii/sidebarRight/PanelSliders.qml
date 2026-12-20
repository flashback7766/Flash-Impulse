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
    spacing: compact ? 10 : 5
    visible: options.enable && implicitHeight > 0

    component Level: RowLayout {
        id: level
        required property string icon
        required property string title
        required property real amount
        required property string actionIcon
        property color accent: Impulse.warm
        property color contrast: Impulse.warmInk
        property color thinColor: Impulse.dark ? accent : "#be602b"
        signal adjust(real amount)
        signal configure()
        signal toggle()
        Layout.fillWidth: true
        spacing: 10
        Item {
            Layout.fillWidth: true
            implicitHeight: root.compact ? 45 : 37
            Slider {
                id: slider
                readonly property real gripWidth: root.compact ? 5 : 7
                anchors.fill: parent
                anchors.leftMargin: root.compact ? 0 : 40
                anchors.rightMargin: root.compact ? 0 : 58
                padding: 0
                enabled: level.enabled
                Accessible.name: level.title
                value: level.amount
                // Interpolate external changes only. Dragging always follows the pointer.
                hoverEnabled: true
                property real displayed: visualPosition
                Behavior on displayed { enabled: !slider.pressed && slider.visible; ImpulseMove { time: 195 } }
                onMoved: level.adjust(value)
                background: Rectangle {
                    x: 0
                    y: (slider.height - height) / 2
                    width: slider.width
                    height: root.compact ? 45 : 9
                    radius: height / 2
                    color: Impulse.field
                    Rectangle {
                        width: slider.displayed > 0.985 ? parent.width : Math.max(0, slider.displayed * (parent.width - slider.gripWidth) - (root.compact ? 2 : 0))
                        height: parent.height
                        radius: Math.min(width / 2, height / 2)
                        topRightRadius: slider.displayed > 0.985 ? radius : 4
                        bottomRightRadius: topRightRadius
                        color: root.compact ? level.accent : level.thinColor
                    }
                }
                handle: Rectangle {
                    x: Math.round(slider.displayed * (slider.width - width))
                    y: (slider.height - height) / 2
                    width: slider.gripWidth
                    height: (root.compact ? 49 : 21) + (slider.pressed ? 6 : slider.hovered ? 3 : 0)
                    Behavior on height { ImpulseMove { time: 180; easing.type: Easing.OutBack } }
                    radius: 4
                    color: root.compact ? level.accent : level.thinColor
                    visible: slider.displayed > 0.015 && slider.displayed < 0.985
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: -2
                        color: "transparent"
                        border.width: 2
                        border.color: Impulse.base
                        radius: 5
                    }
                }
            }
            PanelAction {
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: root.compact && slider.displayed <= 0.13 && slider.displayed > 0.015 ? slider.displayed * slider.width + 5 : 0
                implicitWidth: root.compact ? 46 : 31
                symbol: level.icon
                hint: level.title
                ink: root.compact && slider.displayed > 0.13 ? level.contrast : Impulse.ink
                colBackground: "transparent"
                colBackgroundHover: Qt.alpha(Impulse.base, 0.18)
                onClicked: level.toggle()
            }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                anchors.right: parent.right
                // At high values put the label just inside the thumb, clear of its outline.
                anchors.rightMargin: !root.compact ? 0 : slider.displayed > 0.81
                    ? Math.max(8, (1 - slider.displayed) * slider.width + 9) : 8
                scale: slider.pressed ? 1.09 : 1
                Behavior on scale { ImpulseMove { time: 150 } }
                width: root.compact ? 52 : 43
                height: 26
                radius: 10
                color: "transparent"
                ImpulseText {
                    anchors.centerIn: parent
                    text: Math.round(level.amount * 100) + "%"
                    color: root.compact && slider.displayed > 0.81 ? level.contrast : Impulse.ink
                    font.pixelSize: root.compact ? 14 : 13
                    weight: 640
                }
            }
        }
        PanelAction {
            implicitWidth: root.compact ? 45 : 36
            implicitHeight: implicitWidth
            buttonRadius: width / 2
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
        accent: Impulse.cool
        contrast: Impulse.coolInk
        thinColor: Impulse.dark ? accent : "#628cb0"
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
        accent: Impulse.dark ? "#c4c8d6" : "#c2c8d9"
        contrast: "#232935"
        thinColor: Impulse.dark ? accent : "#787f93"
        icon: Audio.source?.audio?.muted ? "mic_off" : "mic"
        title: Translation.tr("Audio input")
        actionIcon: "tune"
        amount: Audio.source?.audio?.volume ?? 0
        onAdjust: v => { if (Audio.source?.audio) Audio.source.audio.volume = v }
        onToggle: Audio.toggleMicMute()
        onConfigure: root.mixerRequested(false)
    }
}
