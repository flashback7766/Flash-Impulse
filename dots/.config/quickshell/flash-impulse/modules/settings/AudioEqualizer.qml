pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell.Services.Pipewire
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import "../../services/audioGraph.js" as Graph

ContentSection {
    id: root
    readonly property var effects: Config.options.audio.effects
    readonly property var frequencies: Graph.frequencies
    readonly property var presets: [
        {displayName: Translation.tr("Flat"), value: 0, bands: [0,0,0,0,0,0,0,0,0,0]},
        {displayName: Translation.tr("Bass"), value: 1, bands: [4,4,3,1,0,-1,0,0,1,1]},
        {displayName: Translation.tr("Voice"), value: 2, bands: [-4,-3,-2,-1,1,2,3,2,0,-1]},
        {displayName: Translation.tr("Detail"), value: 3, bands: [1,1,0,-1,-1,0,1,2,3,2]}
    ]
    readonly property bool online: effects.enabled
        && Pipewire.nodes.values.some(node => node?.name === "effect_input.flash_impulse")
    readonly property int preset: presets.findIndex(p => p.bands.every((v, i) => v === effects.bands[i]))

    function adjust(index, db) {
        if (effects.bands[index] === db) return
        const next = frequencies.map((_, i) => effects.bands[i] ?? 0)
        next[index] = db
        effects.bands = next
    }

    icon: "equalizer"
    title: Translation.tr("Equalizer")
    description: Translation.tr("Frequency in Hz, gain in dB. Double-click a band to reset it.")

    RowLayout {
        Layout.fillWidth: true
        ConfigSwitch {
            buttonIcon: "graphic_eq"
            text: Translation.tr("Audio effects")
            checked: root.effects.enabled
            onToggled: root.effects.enabled = checked
        }
        ImpulseButton {
            implicitHeight: Impulse.rowHeight
            implicitWidth: resetText.implicitWidth + 2 * Impulse.cardInset
            enabled: root.preset !== 0 || root.effects.stereo !== 100 || root.effects.room !== 0
            Accessible.name: resetText.text
            onClicked: {
                root.effects.bands = root.presets[0].bands
                root.effects.stereo = 100
                root.effects.room = 0
            }
            ImpulseText {
                id: resetText
                anchors.centerIn: parent
                text: Translation.tr("Reset all")
                font.pixelSize: 13
                weight: 620
                color: parent.enabled ? Impulse.accent : Impulse.muted
            }
        }
    }
    Timer {
        id: waitForFilter
        running: root.effects.enabled && !root.online
        interval: 2800
        onTriggered: status.failed = true
    }
    ImpulseText {
        id: status
        property bool failed: false
        Layout.fillWidth: true
        Layout.leftMargin: Impulse.gap
        visible: root.effects.enabled && !root.online && failed
        onVisibleChanged: if (!visible) failed = false
        wrapMode: Text.Wrap
        text: Translation.tr("The audio filter did not start. Check PipeWire and WirePlumber, then switch effects on again.")
        color: Impulse.danger
        font.pixelSize: 13
    }
    ConfigSelectionArray {
        Layout.leftMargin: Impulse.gap
        options: root.presets
        currentValue: root.preset
        onSelected: index => root.effects.bands = root.presets[index].bands
    }

    GridLayout {
        id: bands
        Layout.fillWidth: true
        Layout.topMargin: Impulse.gap
        Layout.bottomMargin: Impulse.gap
        columns: width < 428 ? 5 : 10
        uniformCellWidths: true
        columnSpacing: Impulse.tightGap
        rowSpacing: Impulse.gap
        Repeater {
            model: root.frequencies
            delegate: Rectangle {
                id: band
                required property int modelData
                required property int index
                Layout.fillWidth: true
                Layout.preferredWidth: 48
                implicitHeight: bands.columns === 5 ? 162 : 202
                radius: Impulse.controlRadius
                readonly property color tint: slider.value < 0 ? Impulse.blue : Impulse.accent
                readonly property bool engaged: slider.hovered || slider.pressed || slider.visualFocus
                color: engaged ? Impulse.surface : "transparent"
                border.width: slider.visualFocus ? 1 : 0
                border.color: Impulse.accent
                Behavior on color { ColorAnimation { duration: Impulse.ms(125) } }
                ImpulseText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: Impulse.tightGap
                    text: (slider.value > 0 ? "+" : "") + slider.value
                    font.features: ({ "tnum": 1 })
                    font.pixelSize: 13
                    weight: 660
                    color: slider.value || band.engaged ? band.tint : Impulse.muted
                }
                Slider {
                    id: slider
                    objectName: "equalizerBand" + band.index
                    Accessible.name: band.modelData + " Hz"
                    Accessible.description: value + " dB"
                    anchors.fill: parent
                    anchors.topMargin: 23
                    anchors.bottomMargin: 23
                    orientation: Qt.Vertical
                    hoverEnabled: true
                    focusPolicy: Qt.StrongFocus
                    padding: 8
                    snapMode: Slider.SnapAlways
                    from: -12
                    to: 12
                    stepSize: 1
                    value: root.effects.bands[band.index] ?? 0
                    onMoved: root.adjust(band.index, value)
                    Keys.onDeletePressed: root.adjust(band.index, 0)
                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_0) {
                            root.adjust(band.index, 0)
                            event.accepted = true
                        }
                    }
                    TapHandler { onDoubleTapped: root.adjust(band.index, 0) }
                    readonly property real center: height / 2
                    property real drawn: topPadding + visualPosition * availableHeight
                    Behavior on drawn {
                        enabled: !slider.pressed
                        ImpulseMove { time: 175 }
                    }
                    background: Item {
                        Rectangle {
                            anchors.centerIn: parent
                            width: 4
                            height: slider.availableHeight
                            radius: 2
                            color: Impulse.field
                        }
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: Math.min(slider.center, slider.drawn)
                            height: Math.abs(slider.center - slider.drawn)
                            width: 4
                            radius: 2
                            color: band.tint
                        }
                        Rectangle {
                            anchors.centerIn: parent
                            width: 14
                            height: 1
                            color: Impulse.muted
                            opacity: 0.6
                        }
                    }
                    handle: Rectangle {
                        x: (slider.width - width) / 2
                        y: slider.drawn - height / 2
                        width: slider.pressed ? 26 : 20
                        height: band.engaged ? 9 : 7
                        radius: height / 2
                        color: slider.pressed ? Impulse.ink : band.tint
                        Behavior on width { ImpulseMove { time: 120 } }
                        Behavior on height { ImpulseMove { time: 120 } }
                        Behavior on color { ColorAnimation { duration: Impulse.ms(110) } }
                    }
                }
                ImpulseText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: Impulse.tightGap
                    text: band.modelData < 1000 ? String(band.modelData) : band.modelData / 1000 + "k"
                    weight: 570
                    font.pixelSize: 13
                    color: band.engaged ? Impulse.ink : Impulse.muted
                }
            }
        }
    }

    ConfigSlider {
        Layout.fillWidth: true
        buttonIcon: "spatial_audio"
        text: Translation.tr("Stereo width")
        from: 0
        to: 160
        stepSize: 1
        stopIndicatorValues: [100]
        value: root.effects.stereo
        onMoved: root.effects.stereo = Math.round(value)
        showValue: true
        valueDecimals: 0
        valueSuffix: "%"
        usePercentTooltip: false
    }
    ConfigSlider {
        Layout.fillWidth: true
        enabled: root.effects.stereo > 0
        buttonIcon: "surround_sound"
        text: Translation.tr("Room effect")
        from: 0
        to: 100
        stepSize: 1
        value: root.effects.room
        onMoved: root.effects.room = Math.round(value)
        showValue: true
        valueDecimals: 0
        valueSuffix: "%"
    }
}
