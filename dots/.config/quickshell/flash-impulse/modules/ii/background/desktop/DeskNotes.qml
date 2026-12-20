import QtQuick
import QtQuick.Controls
import qs.modules.common
import qs.modules.common.widgets
import qs.services

Item {
    id: root
    required property bool editing
    ImpulseText {
        id: title
        anchors { top: parent.top; left: parent.left; margins: Impulse.cardInset }
        text: Translation.tr("Notes")
        weight: 640
        color: Impulse.accent
    }
    ScrollView {
        anchors { top: title.bottom; left: parent.left; right: parent.right; bottom: parent.bottom; margins: Impulse.cardInset }
        enabled: !root.editing
        clip: true
        TextArea {
            text: Persistent.states.desktopNote
            onTextChanged: if (activeFocus && text !== Persistent.states.desktopNote) Persistent.states.desktopNote = text
            placeholderText: Translation.tr("Write a note…")
            placeholderTextColor: Impulse.muted
            font.family: Appearance.font.family.main
            font.pixelSize: 15
            color: Impulse.ink
            padding: 0
            background: null
            wrapMode: TextEdit.Wrap
            selectByMouse: true
        }
    }
}
