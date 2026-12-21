pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import qs.services

// Fold only a wholly successful batch. Permission prompts, failed actions,
// questions and undo buttons must always stay in the transcript.
ColumnLayout {
    id: group
    required property var owner
    readonly property var commands: [owner, ...(owner?.completedPeers ?? [])]
    readonly property bool files: commands.every(m => m?.functionName === "read_file")
    property bool expanded: false
    onOwnerChanged: expanded = false
    spacing: 0
    ImpulseButton {
        Layout.fillWidth: true
        implicitHeight: Impulse.rowHeight
        colBackground: Impulse.surface
        colBackgroundHover: Impulse.raised
        Accessible.name: label.text
        Accessible.description: group.expanded ? Translation.tr("Hide output") : Translation.tr("Show output")
        onClicked: group.expanded = !group.expanded
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            spacing: Impulse.gap
            MaterialSymbol {
                iconSize: 17
                color: Impulse.muted
                text: group.files ? "file_copy" : "done_all"
            }
            ImpulseText {
                id: label
                text: (group.files ? Translation.tr("Files read") : Translation.tr("Actions completed"))
                    + "  ·  " + group.commands.length
                font.pixelSize: 13
                weight: 610
            }
            ImpulseText {
                Layout.fillWidth: true
                color: Impulse.muted
                font.pixelSize: 12
                horizontalAlignment: Text.AlignRight
                text: group.files ? group.commands.map(c => c?.commandText.split("\n")[0].split("/").pop()).join(", ") : ""
            }
            MaterialSymbol {
                text: "expand_more"
                iconSize: 18
                rotation: group.expanded ? 180 : 0
                Behavior on rotation { ImpulseMove { time: 165 } }
            }
        }
    }
    Item {
        id: details
        Layout.fillWidth: true
        clip: true
        property real reveal: group.expanded ? 1 : 0
        Behavior on reveal { ImpulseMove { time: group.expanded ? 215 : 155 } }
        implicitHeight: reveal * (body.implicitHeight + Impulse.tightGap)
        opacity: reveal
        enabled: group.expanded
        Loader {
            id: body
            y: Impulse.tightGap
            width: parent.width
            active: group.expanded || details.reveal > 0
            sourceComponent: ColumnLayout {
                spacing: Impulse.tightGap
                Repeater {
                    model: group.commands
                    delegate: MessageCommandBlock {
                        required property var modelData
                        Layout.fillWidth: true
                        messageData: modelData
                        title: modelData?.commandTitle ?? ""
                        showPrompt: modelData?.commandShowPrompt ?? true
                    }
                }
            }
        }
    }
}
