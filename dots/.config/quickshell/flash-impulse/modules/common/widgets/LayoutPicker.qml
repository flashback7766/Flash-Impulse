pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.services

ColumnLayout {
    id: root
    spacing: 6
    readonly property string bar: Config.options.bar.layout
    readonly property string panel: Config.options.sidebar.layout

    component Choice: RippleButton {
        id: choice
        required property string label
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: 36
        buttonRadius: 16
        colBackground: Appearance.colors.colLayer2
        Accessible.name: label
        contentItem: StyledText {
            text: choice.label
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            font.pixelSize: 13
            font.weight: Font.DemiBold
            color: choice.toggled ? Appearance.colors.colOnPrimary : Appearance.colors.colOnLayer1
        }
    }

    StyledText { text: Translation.tr("Layout presets") }
    RowLayout {
        Layout.fillWidth: true
        Choice {
            label: "A · Floating"
            toggled: root.bar === "floating" && root.panel === "compact"
            onClicked: {
                Config.options.bar.layout = "floating"
                Config.options.sidebar.layout = "compact"
            }
        }
        Choice {
            label: "B · Unified"
            toggled: root.bar === "unified" && root.panel === "full"
            onClicked: {
                Config.options.bar.layout = "unified"
                Config.options.sidebar.layout = "full"
            }
        }
    }
    StyledText { text: Translation.tr("Horizontal bar"); Layout.topMargin: 4 }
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
    StyledText { text: Translation.tr("Right panel"); Layout.topMargin: 4 }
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
    StyledText {
        visible: root.panel !== "classic"
        text: Translation.tr("Swap shortcuts")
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
            model: Config.panelShortcuts
            delegate: Choice {
                id: slot
                required property int index
                required property string modelData
                label: modelData
                toggled: editor.first === index
                contentItem: MaterialSymbol {
                    text: editor.symbols[slot.modelData]
                    iconSize: 20
                    horizontalAlignment: Text.AlignHCenter
                    color: slot.toggled ? Appearance.colors.colOnPrimary : Appearance.colors.colOnLayer1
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
