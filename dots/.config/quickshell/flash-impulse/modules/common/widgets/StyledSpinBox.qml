import qs.modules.common
import qs.modules.common.functions
import QtQuick
import QtQuick.Controls

/**
 * Material 3 styled SpinBox component.
 */
SpinBox {
    id: root

    property real baseHeight: Impulse.controlHeight
    property real radius: Appearance.rounding.small
    property real innerButtonRadius: Appearance.rounding.unsharpen
    editable: true

    opacity: root.enabled ? 1 : 0.4

    background: Rectangle {
        color: Impulse.surface
        border.width: 1
        border.color: root.activeFocus ? Impulse.accent : Impulse.line
        Behavior on border.color { ColorAnimation { duration: Impulse.ms(130) } }
        radius: root.radius
    }

    // Use SpinBox's native editor contract. Partial text must never write
    // intermediate values into a live config while a number is being typed.
    leftPadding: baseHeight + 3
    rightPadding: baseHeight + 3
    topPadding: 0
    bottomPadding: 0
    textFromValue: (value, locale) => String(value)
    valueFromText: (text, locale) => {
        const trimmed = text.trim()
        if (!trimmed || trimmed === "-" || trimmed === "+") return root.value
        const value = Number.fromLocaleString(locale, trimmed)
        return Number.isFinite(value) ? value : root.value
    }
    implicitWidth: leftPadding + rightPadding + Math.max(46, metrics.advanceWidth + 8)
    implicitHeight: baseHeight
    contentItem: StyledTextInput {
        id: editor
        TextMetrics {
            id: metrics
            font: editor.font
            text: String(Math.max(Math.abs(root.from), Math.abs(root.to))) + (Math.min(root.from, root.to) < 0 ? "-" : "")
        }
        text: root.displayText
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        readOnly: !root.editable
        selectByMouse: true
        property bool freshFocus: true
        onActiveFocusChanged: {
            freshFocus = true
            if (activeFocus && root.visualFocus) selectAll()
        }
        TapHandler {
            onTapped: {
                if (editor.freshFocus) editor.selectAll()
                editor.freshFocus = false
            }
        }
        onTextEdited: freshFocus = false
        Keys.onShortcutOverride: event => {
            if (event.matches(StandardKey.SelectAll)) event.accepted = true
        }
        Keys.onPressed: event => {
            if (event.matches(StandardKey.SelectAll)) {
                selectAll()
                event.accepted = true
            }
        }
        clip: true
        color: Impulse.ink
        font.family: Appearance.font.family.numbers
        font.variableAxes: Appearance.font.variableAxes.numbers
        font.pixelSize: Appearance.font.pixelSize.small
        validator: root.validator
        inputMethodHints: Qt.ImhFormattedNumbersOnly
        Keys.onEscapePressed: event => {
            text = String(root.value)
            deselect()
            root.forceActiveFocus()
        }
    }

    down.indicator: Rectangle {
        anchors {
            verticalCenter: parent.verticalCenter
            left: parent.left
        }
        implicitHeight: root.baseHeight
        implicitWidth: root.baseHeight
        topLeftRadius: root.radius
        bottomLeftRadius: root.radius
        topRightRadius: root.innerButtonRadius
        bottomRightRadius: root.innerButtonRadius

        opacity: root.down.indicator.enabled ? 1 : 0.35
        color: root.down.pressed ? Impulse.field : root.down.hovered ? Impulse.raised : "transparent"
        Behavior on opacity { ImpulseMove { time: 120 } }
        Behavior on color {
            ColorAnimation { duration: Impulse.ms(115) }
        }

        MaterialSymbol {
            anchors.centerIn: parent
            text: "remove"
            iconSize: 20
            color: Appearance.colors.colOnLayer2
        }
    }

    up.indicator: Rectangle {
        anchors {
            verticalCenter: parent.verticalCenter
            right: parent.right
        }
        implicitHeight: root.baseHeight
        implicitWidth: root.baseHeight
        topRightRadius: root.radius
        bottomRightRadius: root.radius
        topLeftRadius: root.innerButtonRadius
        bottomLeftRadius: root.innerButtonRadius

        opacity: root.up.indicator.enabled ? 1 : 0.35
        color: root.up.pressed ? Impulse.field : root.up.hovered ? Impulse.raised : "transparent"
        Behavior on opacity { ImpulseMove { time: 120 } }
        Behavior on color {
            ColorAnimation { duration: Impulse.ms(115) }
        }

        MaterialSymbol {
            anchors.centerIn: parent
            text: "add"
            iconSize: 20
            color: Appearance.colors.colOnLayer2
        }
    }
}
