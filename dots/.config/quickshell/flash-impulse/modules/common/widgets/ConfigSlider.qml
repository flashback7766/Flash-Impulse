import qs.modules.common.widgets
import qs.modules.common
import QtQuick
import QtQuick.Layouts
import qs.services

RowLayout {
    id: root

    // StyledToolTip looks for `hovered` on its parent; a bare RowLayout has no
    // such property, so the tooltip's visible-condition sees `undefined`,
    // treats that as "no hover tracking needed" and shows permanently.
    property alias hovered: rootHoverHandler.hovered
    HoverHandler {
        id: rootHoverHandler
    }
    spacing: Impulse.gap
    Layout.leftMargin: 8
    Layout.rightMargin: 8

    property string text: ""
    property string buttonIcon: ""
    property alias value: slider.value
    property alias live: slider.live
    signal moved()
    property alias stopIndicatorValues: slider.stopIndicatorValues
    property alias stepSize: slider.stepSize
    property bool usePercentTooltip: true
    // The tooltip only shows while dragging, which is no help when the question
    // is what the value currently is.
    property bool showValue: false
    property int valueDecimals: 2
    property string valueSuffix: ""
    property alias from: slider.from
    property alias to: slider.to
    property real textWidth: 120

    RowLayout {
        id: row
        spacing: Impulse.gap

        OptionalMaterialSymbol {
            id: iconWidget
            icon: root.buttonIcon
            iconSize: Appearance.font.pixelSize.larger
            opacity: root.enabled ? 1 : 0.4
        }
        StyledText {
            id: labelWidget
            Layout.preferredWidth: root.textWidth
            text: root.text
            wrapMode: Text.Wrap
            color: Appearance.colors.colOnSecondaryContainer
            opacity: root.enabled ? 1 : 0.4
        }
    }

    StyledSlider {
        id: slider
        // A disabled row has to look disabled all the way across, or the only
        // dimmed thing is the label and the track still invites a drag.
        enabled: root.enabled
        opacity: root.enabled ? 1 : 0.4
        configuration: StyledSlider.Configuration.XS
        readonly property bool settingsWindow: Window.window?.objectName === "flashImpulseSettings"
        highlightColor: settingsWindow ? Impulse.accent : Appearance.colors.colPrimary
        handleColor: highlightColor
        trackColor: settingsWindow ? Impulse.field : Appearance.colors.colSecondaryContainer
        trackWidth: settingsWindow ? 5 : configuration
        Layout.minimumHeight: 34
        handleHeight: settingsWindow ? (pressed ? 23 : 18) : Math.max(33, trackWidth + 9)
        onMoved: root.moved()
        usePercentTooltip: root.usePercentTooltip
        tooltipContent: {
            const preview = valueAt(position)
            return usePercentTooltip ? Math.round(position * 100) + "%" :
                root.showValue ? preview.toFixed(root.valueDecimals) + root.valueSuffix : String(Math.round(preview))
        }
        Accessible.name: root.text
        Behavior on handleHeight { ImpulseMove { time: 125 } }
    }

    StyledText {
        visible: root.showValue
        Layout.preferredWidth: 56
        horizontalAlignment: Text.AlignRight
        text: `${slider.value.toFixed(root.valueDecimals)}${root.valueSuffix}`
        font.family: Appearance.font.family.numbers
        font.pixelSize: Appearance.font.pixelSize.smaller
        color: Appearance.colors.colSubtext
    }
}
