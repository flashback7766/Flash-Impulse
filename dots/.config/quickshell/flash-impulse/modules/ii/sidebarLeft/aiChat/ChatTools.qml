pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets

ChatFlyout {
    id: root
    signal shortcutsRequested()
    preferredWidth: 356
    preferredHeight: Math.min(Math.max(240, anchorY - Impulse.gap), (body.item?.implicitHeight ?? 0) + 2 * Impulse.gap)
    alignRight: true

    Flickable {
        id: viewport
        anchors.fill: parent
        anchors.margins: Impulse.gap
        clip: true
        contentHeight: body.implicitHeight
        contentWidth: width
        boundsBehavior: Flickable.StopAtBounds
        ScrollInput { view: viewport }
        Loader {
            id: body
            active: root.visible
            width: viewport.width
            sourceComponent: ColumnLayout {
                spacing: Impulse.tightGap
                RowLayout {
                    Layout.fillWidth: true
                    ImpulseText {
                        Layout.leftMargin: Impulse.gap
                        Layout.fillWidth: true
                        weight: 680
                        font.pixelSize: 16
                        text: Translation.tr("Tool Mode")
                    }
                    ChatIcon {
                        hint: Translation.tr("Close (Esc)")
                        symbol: "close"
                        onClicked: root.close()
                    }
                }
                Repeater {
                    model: Ai.availableTools
                    delegate: ImpulseButton {
                        id: option
                        required property string modelData
                        Layout.fillWidth: true
                        implicitHeight: Math.max(58, labels.implicitHeight + Impulse.panelInset)
                        toggled: Ai.effectiveTool === modelData
                        colBackgroundHover: Impulse.raised
                        Accessible.name: name.text
                        onClicked: {
                            Ai.setTool(modelData)
                            root.close()
                        }
                        contentItem: RowLayout {
                            spacing: Impulse.controlInset
                            MaterialSymbol {
                                Layout.leftMargin: Impulse.gap
                                text: option.modelData === "functions" ? "build" : option.modelData === "search" ? "search" : "block"
                                iconSize: 19
                                color: option.toggled ? Impulse.accent : Impulse.muted
                            }
                            ColumnLayout {
                                id: labels
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                spacing: Impulse.textGap
                                ImpulseText {
                                    id: name
                                    Layout.fillWidth: true
                                    weight: 650
                                    color: option.toggled ? Impulse.accent : Impulse.ink
                                    text: option.modelData === "functions" ? Translation.tr("All Tools")
                                        : option.modelData === "search" ? Translation.tr("Search Only") : Translation.tr("No Tools")
                                }
                                ImpulseText {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    text: (Ai.toolDescriptions[option.modelData] ?? "").split("\n")[0]
                                    wrapMode: Text.Wrap
                                    font.pixelSize: 12
                                    color: Impulse.muted
                                }
                            }
                            MaterialSymbol {
                                Layout.rightMargin: Impulse.iconGap
                                text: "check"
                                opacity: option.toggled ? 1 : 0
                                scale: 0.8 + 0.2 * opacity
                                Behavior on opacity { ImpulseMove { time: 155 } }
                                iconSize: 18
                                color: Impulse.accent
                            }
                        }
                    }
                }
                Rectangle { visible: cache.visible; Layout.fillWidth: true; implicitHeight: 1; color: Impulse.line }
                ImpulseButton {
                    id: cache
                    visible: Ai.googleAccount || Ai.getModel()?.api_format === "anthropic"
                    Layout.fillWidth: true
                    implicitHeight: Math.max(56, cacheLabel.implicitHeight + Impulse.cardInset)
                    colBackgroundHover: Impulse.raised
                    Accessible.role: Accessible.CheckBox
                    Accessible.name: Translation.tr("Prompt Caching")
                    Accessible.checked: Ai.promptCaching
                    onClicked: {
                        Ai.promptCaching = !Ai.promptCaching
                        Ai.savePersistentState("promptCaching", Ai.promptCaching)
                    }
                    contentItem: RowLayout {
                        ColumnLayout {
                            id: cacheLabel
                            Layout.fillWidth: true
                            Layout.leftMargin: Impulse.gap
                            spacing: Impulse.textGap
                            ImpulseText { text: cache.Accessible.name; weight: 640 }
                            ImpulseText {
                                Layout.fillWidth: true
                                wrapMode: Text.Wrap
                                text: Translation.tr("Save credits by reusing context")
                                color: Impulse.muted
                                font.pixelSize: 12
                            }
                        }
                        ImpulseSwitchIndicator {
                            Layout.rightMargin: Impulse.gap
                            checked: Ai.promptCaching
                            down: cache.down
                        }
                    }
                }
                ImpulseButton {
                    Layout.fillWidth: true
                    implicitHeight: Impulse.rowHeight
                    colBackgroundHover: Impulse.raised
                    Accessible.name: Translation.tr("Keyboard shortcuts")
                    onClicked: {
                        root.close()
                        root.shortcutsRequested()
                    }
                    contentItem: RowLayout {
                        MaterialSymbol { Layout.leftMargin: Impulse.gap; iconSize: 19; text: "keyboard"; color: Impulse.muted }
                        ImpulseText { Layout.fillWidth: true; text: Translation.tr("Keyboard shortcuts") }
                        ImpulseText { Layout.rightMargin: Impulse.gap; text: "F1"; color: Impulse.muted }
                    }
                }
            }
        }
    }
    ScrollEdgeFade { target: viewport; color: Impulse.surface }
}
