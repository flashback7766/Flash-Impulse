pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.services

ColumnLayout {
    id: root
    spacing: 8
    readonly property string bar: Config.options.bar.layout
    readonly property string panel: Config.options.sidebar.layout

    component Heading: ImpulseText {
        Layout.fillWidth: true
        Layout.topMargin: 6
        weight: 620
        font.pixelSize: 14
    }
    component Choice: RippleButton {
        id: choice
        required property string label
        transform: ImpulsePop { id: pop; item: choice; hovered: choice.hovered; strength: 0.035; hoverScale: 1.025 }
        onToggledChanged: if (toggled) pop.play()
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: 36
        buttonRadius: 11
        colBackground: Impulse.surface
        colBackgroundHover: Impulse.field
        colBackgroundToggled: Impulse.warmTint
        colBackgroundToggledHover: Qt.lighter(Impulse.warmTint, 1.08)
        Accessible.name: label
        contentItem: ImpulseText {
            text: choice.label
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            font.pixelSize: 13
            weight: choice.toggled ? 660 : 540
            color: choice.toggled ? Impulse.accent : Impulse.ink
        }
    }

    component Preview: Choice {
        id: card
        required property bool floating
        implicitHeight: 111
        buttonRadius: 18
        contentItem: Item {
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 6
                width: Math.min(parent.width - 20, 150)
                height: 64
                radius: 9
                color: Impulse.dark ? "#3a4652" : "#cedbe2"
                Row {
                    x: card.floating ? 5 : 0
                    y: card.floating ? 5 : 0
                    spacing: 7
                    Repeater {
                        model: card.floating ? 3 : 1
                        delegate: Rectangle {
                            width: card.floating ? (parent.parent.width - 24) / 3 : parent.parent.width
                            height: card.floating ? 6 : 9
                            color: Impulse.base
                            topLeftRadius: card.floating ? 3 : 9
                            topRightRadius: topLeftRadius
                            bottomLeftRadius: card.floating ? 3 : 0
                            bottomRightRadius: bottomLeftRadius
                        }
                    }
                }
                Rectangle {
                    anchors { right: parent.right; rightMargin: 5; top: parent.top; topMargin: 15 }
                    width: parent.width * 0.36
                    height: card.floating ? 32 : 44
                    radius: 6
                    color: Impulse.base
                    Row {
                        x: 4; y: 4; spacing: 2
                        Rectangle { width: (parent.parent.width - 10) / 2; height: 8; radius: 3; color: Impulse.warm }
                        Rectangle { width: (parent.parent.width - 10) / 2; height: 8; radius: 3; color: Impulse.cool }
                    }
                    Rectangle { x: 4; y: 16; width: parent.width - 8; height: 4; radius: 2; color: Impulse.field }
                    Rectangle { x: 4; y: 23; width: parent.width - 8; height: 4; radius: 2; color: Impulse.field }
                    Rectangle { visible: !card.floating; x: 4; y: 30; width: parent.width - 8; height: 9; radius: 3; color: Impulse.field }
                }
            }
            RowLayout {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 4
                MaterialSymbol { visible: card.toggled; text: "check"; color: Impulse.accent; iconSize: 17 }
                ImpulseText { text: card.label; weight: 650; color: card.toggled ? Impulse.accent : Impulse.ink }
            }
        }
    }

    Heading { text: Translation.tr("Layout presets"); font.pixelSize: 17; Layout.topMargin: 0 }
    RowLayout {
        Layout.fillWidth: true
        Preview {
            floating: true
            label: "A · Floating"
            toggled: root.bar === "floating" && root.panel === "compact"
            onClicked: {
                Config.options.bar.layout = "floating"
                Config.options.sidebar.layout = "compact"
            }
        }
        Preview {
            floating: false
            label: "B · Unified"
            toggled: root.bar === "unified" && root.panel === "full"
            onClicked: {
                Config.options.bar.layout = "unified"
                Config.options.sidebar.layout = "full"
            }
        }
    }
    Heading { text: Translation.tr("Horizontal bar"); Layout.topMargin: 4 }
    RowLayout {
        Layout.fillWidth: true
        Choice {
            label: Translation.tr("Floating islands")
            toggled: root.bar === "floating"
            onClicked: Config.options.bar.layout = "floating"
        }
        Choice {
            label: Translation.tr("Continuous")
            toggled: root.bar === "unified"
            onClicked: Config.options.bar.layout = "unified"
        }
        Choice {
            label: Translation.tr("Classic")
            toggled: root.bar === "classic"
            onClicked: Config.options.bar.layout = "classic"
        }
    }
    Heading { text: Translation.tr("Right panel"); Layout.topMargin: 4 }
    RowLayout {
        Layout.fillWidth: true
        Choice {
            label: Translation.tr("Compact panel")
            toggled: root.panel === "compact"
            onClicked: Config.options.sidebar.layout = "compact"
        }
        Choice {
            label: Translation.tr("Full height")
            toggled: root.panel === "full"
            onClicked: Config.options.sidebar.layout = "full"
        }
        Choice {
            label: Translation.tr("Classic panel")
            toggled: root.panel === "classic"
            onClicked: Config.options.sidebar.layout = "classic"
        }
    }
    Heading {
        visible: root.panel !== "classic"
        text: Translation.tr("Swap shortcuts")
        font.pixelSize: 13
        color: Impulse.muted
        Layout.topMargin: 4
    }
    RowLayout {
        id: editor
        Layout.fillWidth: true
        visible: root.panel !== "classic"
        property int first: -1
        readonly property var symbols: ({mic: "mic", nightLight: "bedtime", idle: "coffee", game: "gamepad"})
        onVisibleChanged: first = -1
        Repeater {
            model: Config.panelShortcuts.length
            delegate: Choice {
                id: slot
                required property int index
                readonly property string modelData: Config.panelShortcuts[index]
                label: modelData
                toggled: editor.first === index
                contentItem: MaterialSymbol {
                    id: slotGlyph
                    transform: ImpulsePop { id: slotPop; item: slotGlyph; strength: 0.28 }
                    onTextChanged: slotPop.play()
                    text: editor.symbols[slot.modelData]
                    iconSize: 20
                    horizontalAlignment: Text.AlignHCenter
                    color: slot.toggled ? Impulse.accent : Impulse.ink
                }
                onClicked: {
                    if (editor.first < 0) {
                        editor.first = index
                        return
                    }
                    const order = Config.panelShortcuts.slice()
                    const old = order[editor.first]
                    order[editor.first] = order[index]
                    order[index] = old
                    editor.first = -1
                    Config.options.sidebar.shortcutOrder = order
                }
            }
        }
    }
}
