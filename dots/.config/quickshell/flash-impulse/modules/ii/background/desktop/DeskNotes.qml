pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import qs.services

DeskSurface {
    id: root
    implicitWidth: 210
    implicitHeight: 130

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: root.inset
        spacing: root.gap

        RowLayout {
            visible: root.settings.header
            Layout.fillWidth: true
            spacing: Impulse.iconGap
            MaterialSymbol {
                text: "edit_note"
                iconSize: root.titleSize + 5
                color: root.accent
            }
            DeskText {
                widget: root
                Layout.fillWidth: true
                text: Translation.tr("Notes")
                weight: 650
                font.pixelSize: root.titleSize
            }
            DeskText {
                widget: root
                visible: root.settings.counter && editor.activeFocus && !root.editing && editor.length > 0
                text: Translation.tr("%1 characters").arg(editor.length)
                color: root.muted
                font.pixelSize: root.captionSize
            }
        }

        ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 0
            enabled: !root.editing
            clip: true
            contentWidth: availableWidth
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
            TextArea {
                id: editor
                textFormat: TextEdit.PlainText
                text: Persistent.states.desktopNote
                onTextChanged: if (activeFocus && text !== Persistent.states.desktopNote) Persistent.states.desktopNote = text
                placeholderText: Translation.tr("Write a note…")
                placeholderTextColor: root.muted
                font.family: root.settings.font || Appearance.font.family.main
                font.weight: root.settings.weight
                horizontalAlignment: root.textAlign
                font.pixelSize: root.bodySize
                color: root.ink
                selectionColor: root.highlight
                selectedTextColor: Impulse.warmInk
                padding: 0
                background: null
                wrapMode: TextEdit.Wrap
                selectByMouse: true
            }
        }
    }
}
