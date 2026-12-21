pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import qs.services

RowLayout {
    id: row
    required property var board
    required property var field
    readonly property string key: board.selected
    readonly property string name: field.name
    readonly property string label: Translation.tr(field.title)
    readonly property var overrideValue: board.styles[key]?.[name]
    readonly property var value: name === "opacity" ? board.opacityFor(key)
        : name === "blur" ? board.blurFor(key) : overrideValue ?? field.value
    readonly property bool customized: overrideValue !== undefined
    readonly property bool compact: width < 385
    readonly property bool shared: name === "opacity" || name === "blur"

    function update(newValue) {
        board.setAppearance(name, newValue)
    }
    Layout.fillWidth: true
    Layout.leftMargin: Impulse.controlInset
    Layout.rightMargin: key ? 0 : Impulse.controlInset
    Layout.preferredHeight: Impulse.rowHeight
    spacing: Impulse.gap

    ImpulseText {
        Layout.preferredWidth: row.compact ? 92 : 148
        Layout.minimumWidth: 0
        Layout.fillWidth: row.field.type === "flag"
        wrapMode: Text.Wrap
        maximumLineCount: 2
        text: row.label
        font.pixelSize: 13
    }

    Loader {
        Layout.fillWidth: row.field.type !== "flag"
        Layout.minimumWidth: 0
        Layout.preferredHeight: Impulse.rowHeight
        sourceComponent: {
            switch (row.field.type) {
            case "range": return slider
            case "choice": return select
            case "flag": return toggle
            case "font": return fontSelector
            default: return textEntry
            }
        }
    }

    ImpulseButton {
        id: reset
        visible: !!row.key
        implicitWidth: Impulse.rowHeight
        implicitHeight: Impulse.rowHeight
        enabled: row.customized
        Accessible.name: row.shared ? Translation.tr("Use shared value") : Translation.tr("Reset %1").arg(row.label)
        onClicked: row.update(null)
        MaterialSymbol {
            anchors.centerIn: parent
            text: row.customized ? "restart_alt" : row.shared ? "link" : "remove"
            color: reset.hovered ? Impulse.accent : Impulse.muted
            iconSize: 18
        }
        StyledToolTip { text: reset.Accessible.name }
    }

    Component {
        id: slider
        RowLayout {
            spacing: Impulse.gap
            StyledSlider {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.preferredHeight: Impulse.rowHeight
                from: row.name === "opacity" ? row.board.catalog[row.key]?.minOpacity ?? 0 : row.field.min
                to: row.field.max
                stepSize: row.field.step
                snapMode: StyledSlider.SnapAlways
                value: row.value
                tooltipContent: Math.round(value) + row.field.unit
                Accessible.name: row.label
                onMoved: row.update(Math.round(value))
            }
            ImpulseText {
                Layout.preferredWidth: 44
                horizontalAlignment: Text.AlignRight
                text: row.value + row.field.unit
                font.pixelSize: 13
                font.features: ({ "tnum": 1 })
                color: row.customized ? Impulse.accent : Impulse.ink
            }
        }
    }

    Component {
        id: select
        StyledComboBox {
            textRole: "title"
            model: row.field.labels.map(title => ({title: Translation.tr(title)}))
            currentIndex: row.value
            Accessible.name: row.label
            buttonRadius: Impulse.controlRadius
            colBackground: Impulse.card
            onActivated: index => row.update(index)
        }
    }

    Component {
        id: toggle
        ImpulseButton {
            id: switchButton
            implicitWidth: Impulse.rowHeight + 2 * Impulse.gap
            Accessible.role: Accessible.CheckBox
            Accessible.name: row.label
            Accessible.checked: row.value
            onClicked: row.update(!row.value)
            ImpulseSwitchIndicator {
                anchors.centerIn: parent
                checked: row.value
                down: switchButton.down
            }
        }
    }

    Component {
        id: fontSelector
        ImpulseButton {
            id: fontButton
            colBackground: Impulse.card
            Accessible.name: row.label
            onClicked: picker.open()
            contentItem: RowLayout {
                ImpulseText {
                    Layout.fillWidth: true
                    Layout.leftMargin: Impulse.iconGap
                    text: row.value || Translation.tr("System")
                    font.pixelSize: 13
                }
                MaterialSymbol { text: "expand_more"; iconSize: 19; color: Impulse.muted }
            }
            DeskFontPicker {
                id: picker
                current: row.value
                monospace: row.key === "terminal"
                onPicked: family => row.update(family)
            }
        }
    }

    Component {
        id: textEntry
        RowLayout {
            readonly property bool isColor: row.field.type === "color"
            spacing: Impulse.gap
            Repeater {
                model: !parent.isColor || row.compact ? [] : ["#151618", "#f6f5f1", "#ffa15f", "#adcff0"]
                delegate: ImpulseButton {
                    id: swatch
                    required property string modelData
                    implicitWidth: 26
                    implicitHeight: Impulse.rowHeight
                    Accessible.name: modelData
                    onClicked: row.update(modelData)
                    Rectangle {
                        anchors.centerIn: parent
                        width: swatch.hovered ? 22 : 19
                        height: width
                        radius: width / 2
                        color: swatch.modelData
                        border.width: 1
                        border.color: Qt.alpha(Impulse.ink, 0.22)
                        Behavior on width { ImpulseMove { time: 115 } }
                    }
                }
            }
            TextField {
                id: editor
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                implicitHeight: Impulse.rowHeight
                readonly property bool colorField: row.field.type === "color"
                readonly property bool valid: !colorField || !text || /^#[A-Fa-f0-9]{6}$/.test(text)
                color: valid ? Impulse.ink : Appearance.colors.colError
                placeholderTextColor: Impulse.muted
                placeholderText: colorField ? "#RRGGBB" : row.name === "timePattern" ? "hh:mm" : "ddd, d MMM"
                Accessible.name: row.label
                text: row.value
                font.family: Appearance.font.family.monospace
                font.pixelSize: 13
                maximumLength: colorField ? 7 : 60
                leftPadding: Impulse.controlInset
                background: Rectangle { color: Impulse.card; radius: Impulse.controlRadius }
                onTextEdited: if (valid) row.update(text.trim() || null)
                onEditingFinished: if (!valid) text = Qt.binding(() => row.value)
                Keys.onEscapePressed: {
                    text = Qt.binding(() => row.value)
                    row.board.forceActiveFocus()
                }
            }
        }
    }
}
