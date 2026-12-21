pragma ComponentBehavior: Bound
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root
    property var messages: Ai.queuedMessages ?? []
    readonly property int count: messages.length
    readonly property var first: messages[0]
    readonly property string preview: {
        const label = typeof first === "string" ? first : first?.text ?? ""
        const name = first?.attachment?.path?.split("/").pop()
        return [name, label.replace(/\s+/g, " ")].filter(Boolean).join("  ·  ")
    }
    visible: count || implicitHeight > 0
    enabled: count > 0
    clip: true
    radius: Impulse.cardRadius
    color: Impulse.surface
    implicitHeight: count ? 52 : 0
    opacity: count ? 1 : 0
    Behavior on implicitHeight { ImpulseMove { time: 160 } }
    Behavior on opacity { ImpulseMove { time: 130 } }

    RowLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Impulse.cardInset
        anchors.rightMargin: Impulse.iconGap
        anchors.bottom: parent.bottom
        height: 52
        spacing: Impulse.iconGap
        MaterialSymbol { text: "schedule_send"; iconSize: 19; color: Impulse.accent }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            spacing: 0
            ImpulseText {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                weight: 650
                font.pixelSize: 13
                animateChange: true
                text: Translation.tr("Queued · %1").arg(root.count)
            }
            ImpulseTrackText {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                size: 13
                weight: 510
                color: Impulse.muted
                text: root.preview
                duration: 155
            }
        }
        ChatIcon {
            visible: root.count > 1
            hint: Translation.tr("Remove first queued message")
            symbol: "playlist_remove"
            onClicked: Ai.queuedMessages = Ai.queuedMessages.slice(1)
        }
        ChatIcon {
            hint: Translation.tr("Discard queued messages")
            symbol: "close"
            onClicked: Ai.clearQueue()
        }
    }
}
