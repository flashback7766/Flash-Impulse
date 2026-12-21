pragma ComponentBehavior: Bound

import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts

/**
 * What the keyboard can do here, on Ctrl+/.
 *
 * The shortcuts were only ever discoverable by reading the source or the
 * placeholder text, which between them named three of them.
 */
Item {
    id: root

    property bool shown: false

    visible: root.shown || opacity > 0
    enabled: root.shown
    opacity: root.shown ? 1 : 0
    Behavior on opacity {
        ImpulseMove { time: 180 }
    }

    // One column width for every chip, so the descriptions line up instead of
    // stepping in and out with the length of each key, but shrinks on narrow
    // sidebars so the description keeps a usable measure.
    readonly property real chipWidth: Math.max(104, Math.min(122, root.width * 0.36))

    readonly property var groups: [
        {
            label: Translation.tr("Conversation"),
            items: [
                ["Enter", Translation.tr("Send · approve a waiting command")],
                ["Shift+Enter", Translation.tr("New line")],
                ["Esc", Translation.tr("Reject a waiting command · close a panel")],
                ["Ctrl+E", Translation.tr("Reword your last question")],
                ["Ctrl+Shift+C", Translation.tr("Copy the last answer")],
                ["↑ / ↓", Translation.tr("Walk back through what you've asked")]
            ]
        },
        {
            label: Translation.tr("Getting around"),
            items: [
                ["Ctrl+K", Translation.tr("Chat history")],
                ["Ctrl+Shift+O", Translation.tr("New chat")],
                ["Ctrl+M", Translation.tr("Model picker")],
                ["Ctrl+,", Translation.tr("Assistant settings")],
                ["Ctrl+/  ·  F1", Translation.tr("This list")],
                ["PgUp / PgDn", Translation.tr("Scroll the conversation")]
            ]
        },
        {
            label: Translation.tr("Behaviour"),
            items: [
                ["Shift+Tab", Translation.tr("Cycle permission mode")],
                ["Ctrl+1…9", Translation.tr("Switch model by position")],
                ["/", Translation.tr("Commands")]
            ]
        },
        {
            label: Translation.tr("The sidebar itself"),
            items: [
                ["Ctrl+O", Translation.tr("Expand")],
                ["Ctrl+P", Translation.tr("Pin")],
                ["Ctrl+D", Translation.tr("Detach")],
                [Translation.tr("Drag the edge"), Translation.tr("Resize · double-click resets")]
            ]
        }
    ]

    MouseArea {
        anchors.fill: parent
        onClicked: root.shown = false
    }

    Rectangle {
        id: panel
        anchors.fill: parent
        // Opaque for the same reason the history sheet is: a list of key names
        // over a conversation is unreadable against it.
        color: Impulse.base
        radius: Impulse.panelRadius
        border.width: 1
        border.color: Impulse.line

        transform: Translate { y: 12 * (1 - root.opacity) }

        // hoverEnabled too: without it this swallows clicks but not hover, and a
        // hovered control underneath keeps its tooltip floating over the sheet.
        MouseArea { anchors.fill: parent; hoverEnabled: true }

        // Built on first open, like the settings sheet: a reference card nobody looks
        // at twice should not be occupying memory for the whole session.
        Loader {
            id: contentLoader
            anchors.fill: parent
            anchors.margins: Impulse.panelInset
            active: root.shown || root.opacity > 0
            sourceComponent: ColumnLayout {
                spacing: Impulse.gap

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Impulse.gap

                    ImpulseText {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        font.pixelSize: 21
                        weight: 680
                        color: Impulse.ink
                        text: Translation.tr("Keyboard")
                    }

                    ImpulseButton {
                        implicitWidth: 40
                        implicitHeight: 40
                        onClicked: root.shown = false
                        contentItem: MaterialSymbol {
                            horizontalAlignment: Text.AlignHCenter
                            text: "close"
                            iconSize: 22
                            color: Impulse.ink
                        }
                        StyledToolTip { text: Translation.tr("Close (Esc)") }
                    }
                }

                // No Flickable: inside one, children are parented to contentItem,
                // whose width is contentWidth — zero unless set — so `width:
                // parent.width` collapsed the entire list to nothing. The list is
                // short and fixed, and the sheet is full height, so it just fits.
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.alignment: Qt.AlignTop

                    ColumnLayout {
                        id: shortcutColumn
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignTop
                        spacing: Impulse.textGap

                        Repeater {
                            model: root.groups

                            delegate: ColumnLayout {
                                id: group
                                required property var modelData
                                Layout.fillWidth: true
                                spacing: 2

                                ImpulseText {
                                    Layout.topMargin: 8
                                    font.pixelSize: 11
                                    weight: 640
                                    font.capitalization: Font.AllUppercase
                                    font.letterSpacing: 0.6
                                    color: Impulse.muted
                                    text: group.modelData.label
                                }

                                Repeater {
                                    model: group.modelData.items

                                    delegate: RowLayout {
                                        id: shortcut
                                        required property var modelData
                                        Layout.fillWidth: true
                                        Layout.topMargin: 3
                                        spacing: Impulse.gap

                                        Rectangle {
                                            Layout.alignment: Qt.AlignTop
                                            implicitWidth: root.chipWidth
                                            implicitHeight: 24
                                            radius: Impulse.smallRadius
                                            color: Impulse.surface
                                            border.width: 1
                                            border.color: Impulse.line

                                            ImpulseText {
                                                id: keyLabel
                                                anchors.centerIn: parent
                                                width: parent.width - 10
                                                horizontalAlignment: Text.AlignHCenter
                                                elide: Text.ElideRight
                                                font.family: Appearance.font.family.monospace
                                                font.pixelSize: 12
                                                color: Impulse.ink
                                                text: shortcut.modelData[0]
                                            }
                                        }

                                        ImpulseText {
                                            Layout.fillWidth: true
                                            Layout.minimumWidth: 0
                                            Layout.alignment: Qt.AlignVCenter
                                            wrapMode: Text.Wrap
                                            elide: Text.ElideNone
                                            font.pixelSize: 12
                                            color: Impulse.ink
                                            text: shortcut.modelData[1]
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Item { Layout.fillWidth: true; Layout.fillHeight: true }
                }
            }
        }
    }
}
