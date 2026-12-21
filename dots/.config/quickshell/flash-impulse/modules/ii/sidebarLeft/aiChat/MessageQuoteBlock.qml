import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

/**
 * A blockquote, with the accent bar that Qt's markdown renderer doesn't draw.
 * Matches the AI sidebar's card surface; only the warm accent bar tells it apart.
 */
Item {
    id: root

    // Named to match the other block delegates; AiMessage.saveMessage() walks these.
    property string segmentContent: ""
    property bool editing: false
    property bool renderMarkdown: true
    property bool enableMouseSelection: false
    property var messageData: null
    // Lets AiMessage.saveMessage() put the "> " markers back when re-serialising.
    readonly property bool isQuoteBlock: true

    Layout.fillWidth: true
    implicitHeight: background.implicitHeight

    Rectangle {
        id: background
        anchors.left: parent.left
        anchors.right: parent.right
        implicitHeight: quoteText.implicitHeight + 16
        color: Impulse.card
        border.width: 1
        border.color: Impulse.line
        radius: Impulse.cardRadius
        clip: true

        Rectangle { // Accent bar
            anchors {
                left: parent.left
                top: parent.top
                bottom: parent.bottom
                topMargin: 8
                bottomMargin: 8
            }
            width: 3
            radius: Impulse.smallRadius
            color: Impulse.warm
        }

        TextArea {
            id: quoteText
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                leftMargin: 12
                rightMargin: 10
                topMargin: 8
            }
            background: null
            padding: 0
            leftPadding: 0
            rightPadding: 0
            topPadding: 0
            bottomPadding: 0
            readOnly: !root.editing
            selectByMouse: root.enableMouseSelection || root.editing
            renderType: Text.NativeRendering
            font.family: Appearance.font.family.reading
            font.hintingPreference: Font.PreferNoHinting
            font.pixelSize: 15
            font.italic: true
            horizontalAlignment: TextEdit.AlignLeft
            color: Impulse.ink
            palette.text: Impulse.ink
            palette.link: Impulse.blue
            selectedTextColor: Impulse.ink
            selectionColor: Qt.alpha(Impulse.blue, Impulse.dark ? 0.35 : 0.22)
            wrapMode: TextEdit.Wrap
            textFormat: root.renderMarkdown ? TextEdit.MarkdownText : TextEdit.PlainText
            text: root.segmentContent

            onTextChanged: if (root.editing) root.segmentContent = text
            onLinkActivated: link => Qt.openUrlExternally(link)
        }
    }
}
