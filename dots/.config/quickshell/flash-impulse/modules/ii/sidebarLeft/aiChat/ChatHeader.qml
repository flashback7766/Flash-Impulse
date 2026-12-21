pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import qs.services

ColumnLayout {
    id: root
    signal historyRequested()
    signal settingsRequested()
    signal newRequested()
    property bool expanded: false
    readonly property bool hasChat: Ai.currentChatHasConversation
    readonly property bool tight: width < 380
    readonly property real context: Math.max(1, Ai.contextWindowTokens)
    // Estimating a long chat requires walking every message. Only do it
    // for an open inspector, never on every streamed token in the header.
    readonly property int tokens: Ai.tokenCount.total > 0 ? Ai.tokenCount.total
        : expanded && hasChat ? Ai.estimateChatTokens() : 0
    readonly property string stats: {
        const parts = []
        if (Ai.tokenCount.total > 0)
            parts.push(Translation.tr("%1 tokens").arg(compact(Ai.tokenCount.total)))
        if (Ai.generationSpeed > 0 && (!tight || !parts.length))
            parts.push(Translation.tr("%1 t/s").arg(Ai.generationSpeed.toFixed(1)))
        if (Ai.sessionCost > 0.0001 && (!tight || !parts.length))
            parts.push("$" + Ai.sessionCost.toFixed(4))
        if (!parts.length && Ai.sessionSummary.length) parts.push(Translation.tr("Condensed"))
        return parts.join("  ·  ")
    }
    function compact(n) {
        return n < 1000 ? String(n) : n < 1000000 ? (n / 1000).toFixed(1) + "k" : (n / 1000000).toFixed(1) + "M"
    }

    spacing: Impulse.tightGap
    onHasChatChanged: if (!hasChat) expanded = false
    Connections {
        target: Ai
        function onChatOpened() { root.expanded = false }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Impulse.textGap
        ImpulseButton {
            id: title
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            implicitHeight: Impulse.touchHeight
            Accessible.name: root.hasChat ? Translation.tr("Context usage") : Translation.tr("Chat history (Ctrl+K)")
            onClicked: {
                if (!root.hasChat) root.historyRequested()
                else root.expanded = !root.expanded
            }
            contentItem: RowLayout {
                spacing: Impulse.controlInset
                ImpulseMark { Layout.leftMargin: Impulse.tightGap }
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 0
                    ImpulseText {
                        id: titleText
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        animateChange: true
                        text: root.hasChat ? Ai.currentChatTitle || Ai.chatIndex.find(c => c.id === Ai.currentChatId)?.title
                            || Translation.tr("Assistant") : Translation.tr("Assistant")
                        maximumLineCount: 1
                        font.pixelSize: 16
                        weight: 680
                    }
                    ImpulseTrackText {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: root.stats
                        visible: !!text
                        size: 12
                        weight: 530
                        distance: 4
                        duration: 135
                        color: Impulse.muted
                        numeric: true
                    }
                }
                MaterialSymbol {
                    visible: root.hasChat && !root.tight
                    text: "expand_more"
                    iconSize: 16
                    color: Impulse.muted
                    rotation: root.expanded ? 180 : 0
                    Behavior on rotation { ImpulseMove { time: 180 } }
                }
            }
            StyledToolTip { text: titleText.truncated ? titleText.text : title.Accessible.name }
        }
        ChatIcon {
            symbol: "history"
            hint: Translation.tr("Chat history (Ctrl+K)")
            onClicked: root.historyRequested()
        }
        ChatIcon {
            symbol: "tune"
            hint: Translation.tr("Settings · temperature %1").arg(Ai.temperature.toFixed(1))
            onClicked: root.settingsRequested()
        }
        ChatIcon {
            symbol: "add"
            glyphSize: 23
            enabled: Ai.canSwitchChat
            hint: enabled ? Translation.tr("New chat") + "  ·  Ctrl+Shift+O" : Translation.tr("Finish or stop the current reply first")
            ink: Impulse.accent
            colBackground: Impulse.warmTint
            colBackgroundHover: Qt.alpha(Impulse.accent, 0.22)
            onClicked: root.newRequested()
        }
    }
    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: details.implicitHeight * opacity
        visible: root.expanded || opacity > 0
        opacity: root.expanded ? 1 : 0
        clip: true
        Behavior on opacity { ImpulseMove { time: 165 } }

        ColumnLayout {
            id: details
            width: parent.width
            spacing: Impulse.iconGap
            ImpulseText {
                Layout.fillWidth: true
                font.pixelSize: 13
                text: Translation.tr("Context: %1 of %2 tokens (%3%)")
                    .arg(root.tokens.toLocaleString(Qt.locale(), "f", 0))
                    .arg(root.context.toLocaleString(Qt.locale(), "f", 0))
                    .arg(Math.round(100 * root.tokens / root.context))
                wrapMode: Text.Wrap
            }
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 4
                color: Impulse.field
                radius: 2
                Rectangle {
                    height: parent.height
                    width: root.tokens ? Math.max(3, parent.width * Math.min(1, root.tokens / root.context)) : 0
                    radius: 2
                    color: root.tokens >= 0.9 * root.context ? Appearance.colors.colError : Impulse.accent
                    Behavior on width { ImpulseMove { time: 170 } }
                }
            }
            ImpulseText {
                Layout.fillWidth: true
                Layout.bottomMargin: Impulse.tightGap
                readonly property var count: Ai.tokenCount
                text: [
                    count.input >= 0 ? Translation.tr("Input: %1 (%2 cached)").arg(count.input).arg(count.cacheRead) : "",
                    count.cacheWrite > 0 ? Translation.tr("Cache write: %1").arg(count.cacheWrite) : "",
                    count.reasoningTokens > 0 ? Translation.tr("Thinking: %1").arg(count.reasoningTokens) : "",
                    count.output >= 0 ? Translation.tr("Output: %1").arg(count.output) : "",
                    Ai.generationSpeed > 0 ? Translation.tr("%1 t/s").arg(Ai.generationSpeed.toFixed(1)) : "",
                    Ai.sessionCost > 0.0001 ? "$" + Ai.sessionCost.toFixed(4) : ""
                ].filter(Boolean).join("  ·  ")
                visible: !!text
                color: Impulse.muted
                font.pixelSize: 12
                wrapMode: Text.Wrap
            }
            ImpulseText {
                Layout.fillWidth: true
                visible: Ai.sessionSummary.length > 0
                color: Impulse.muted
                text: Translation.tr("Condensed") + "  ·  " + Ai.sessionSummary
                wrapMode: Text.Wrap
                maximumLineCount: 2
                font.pixelSize: 12
                HoverHandler { id: summaryHover }
                StyledToolTip {
                    text: Ai.sessionSummary
                    extraVisibleCondition: false
                    alternativeVisibleCondition: summaryHover.hovered
                }
            }
        }
    }
    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Impulse.line }
}
