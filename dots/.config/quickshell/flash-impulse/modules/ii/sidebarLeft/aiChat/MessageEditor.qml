pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets

// Keep a single plain-text editor outside the recycled transcript. Editing
// the original Markdown preserves fences, quotes, tables and blank lines.
Rectangle {
    id: root
    property string messageId: ""
    property var message: null
    readonly property bool shown: !!message
    signal dismissed()

    function open(id) {
        const item = Ai.messageByID[id]
        if (!item?.done || !Ai.conversationIdle) return
        messageId = id
        message = item
        body.item?.begin(item.content)
    }
    function close() {
        message = null
        messageId = ""
        dismissed()
    }
    function save(text) {
        const item = Ai.messageByID[messageId]
        if (!item || item !== message || !Ai.conversationIdle || !text.trim()) return
        if (item.content !== text) {
            item.content = text
            item.rawContent = text
            Ai.persistCurrentChat()
        }
        close()
    }
    Connections {
        target: Ai
        function onChatOpened() { if (root.shown) root.close() }
        function onMessageIDsChanged() {
            if (root.messageId && !Ai.messageByID[root.messageId]) root.close()
        }
    }
    enabled: shown
    visible: shown || opacity > 0
    color: Impulse.base
    opacity: shown ? 1 : 0
    radius: Impulse.cardRadius
    transform: Translate { y: 10 * (1 - root.opacity) }
    Behavior on opacity { ImpulseMove { time: root.shown ? 180 : 115 } }
    MouseArea { anchors.fill: parent; hoverEnabled: true }
    Loader {
        id: body
        anchors.fill: parent
        anchors.margins: Impulse.groupGap
        active: root.visible
        sourceComponent: ColumnLayout {
            spacing: Impulse.groupGap
            function begin(text) {
                editor.text = text
                editor.cursorPosition = 0
                editor.forceActiveFocus()
            }
            RowLayout {
                Layout.fillWidth: true
                ImpulseText {
                    Layout.fillWidth: true
                    text: Translation.tr("Edit message")
                    font.pixelSize: 20
                    weight: 680
                }
                ChatIcon {
                    hint: Translation.tr("Cancel") + "  ·  Esc"
                    symbol: "close"
                    onClicked: root.close()
                }
            }
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                color: Impulse.card
                border.color: editor.activeFocus ? Qt.alpha(Impulse.accent, 0.55) : Impulse.line
                Behavior on border.color { ColorAnimation { duration: Impulse.ms(140) } }
                radius: Impulse.cardRadius
                ScrollView {
                    anchors.fill: parent
                    anchors.margins: Impulse.gap
                    contentWidth: availableWidth
                    clip: true
                    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                    TextArea {
                        id: editor
                        Accessible.name: Translation.tr("Edit message")
                        textFormat: TextEdit.PlainText
                        wrapMode: TextEdit.Wrap
                        selectByMouse: true
                        color: Impulse.ink
                        background: null
                        font.family: Appearance.font.family.reading
                        font.pixelSize: 15
                        selectedTextColor: Impulse.warmInk
                        selectionColor: Impulse.warm
                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_S && (event.modifiers & Qt.ControlModifier)) {
                                root.save(text)
                                event.accepted = true
                            }
                        }
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                ImpulseText {
                    Layout.fillWidth: true
                    text: "Markdown"
                    color: Impulse.muted
                    font.pixelSize: 13
                }
                ImpulseButton {
                    implicitHeight: Impulse.touchHeight
                    implicitWidth: saveLabel.implicitWidth + 2 * Impulse.panelInset
                    colBackground: Impulse.warm
                    colBackgroundHover: Qt.lighter(Impulse.warm, 1.1)
                    enabled: Ai.conversationIdle && !!editor.text.trim()
                    Accessible.name: saveLabel.text
                    contentItem: ImpulseText {
                        id: saveLabel
                        color: Impulse.warmInk
                        horizontalAlignment: Text.AlignHCenter
                        text: Translation.tr("Save") + "  ·  Ctrl+S"
                        weight: 660
                    }
                    onClicked: root.save(editor.text)
                }
            }
        }
    }
}
