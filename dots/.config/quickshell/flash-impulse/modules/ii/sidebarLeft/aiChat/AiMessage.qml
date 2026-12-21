import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell

Item {
    id: root
    required property string modelData
    property int messageIndex
    property var messageData
    signal editRequested(string id)

    // Density is spacing only — type size stays put, since fitting more on
    // screen shouldn't cost legibility.
    readonly property bool compact: Ai.compactMessages
    property real messagePadding: root.compact ? Impulse.gap : Impulse.controlInset
    // Author line to body, and the gap the action row sits behind.
    property real contentSpacing: root.compact ? Impulse.textGap : Impulse.tightGap
    // Between the pieces of one answer — a paragraph, a table, a snippet. Owned
    // here rather than by each block: quote, table and code each carried their
    // own margin, 3, 4 and 7 respectively, so the rhythm of an answer depended
    // on which kinds of block it happened to contain.
    readonly property real blockSpacing: root.compact ? Impulse.iconGap : Impulse.gap
    // Between one exchange and the next. A question and its answer belong
    // together more than two answers do, so a new speaker gets more room than a
    // continuation, and pure machinery gets least.
    readonly property real turnSpacing: root.compact ? Impulse.tightGap : Impulse.gap

    property bool enableMouseSelection: false
    property bool renderMarkdown: true
    property bool isContinuation: false

    readonly property bool isUser: messageData?.role === "user"
    readonly property bool isAssistant: messageData?.role === "assistant"
    readonly property bool isInterface: messageData?.role === "interface"
    // An event marker rather than something someone said: no author, no body,
    // no controls — just the hairline saying what changed and where.
    readonly property bool isDivider: (messageData?.dividerText ?? "").length > 0
    // A HoverHandler rather than a MouseArea underneath: the controls are Qt
    // Quick Controls, they accept hover themselves, and a MouseArea stacked below
    // them stops seeing the pointer the moment it reaches a button. Which meant
    // the row vanished exactly as you went to click something in it.
    readonly property bool hovered: !root.isDivider && (hoverHandler.hovered || touchTools.running)
    readonly property string timeLabel: root.messageData?.timestamp > 0
        ? new Date(root.messageData.timestamp).toLocaleTimeString(Qt.locale(), Locale.ShortFormat) : ""

    // A wide sidebar shouldn't stretch prose to the full window; long lines are
    // hard to track. Code and tables are exempt — they own their own width.
    readonly property real textColumnWidth: Math.min(width, 780)

    // A turn that only ran tools is machinery, not conversation. Given the same
    // breathing room as a paragraph, four commands in a row took half a screen
    // to say four things went fine.
    readonly property bool isMechanical: (root.messageData?.content ?? "").length === 0
        && (((root.messageData?.commandState ?? "").length > 0)
            || ((root.messageData?.toolCalls?.length ?? 0) > 0))

    readonly property var messageBlocks: renderMarkdown
        ? StringUtils.splitMessageBlocks(root.messageData?.content ?? "")
        : [{type: "text", content: root.messageData?.content ?? ""}]

    readonly property string blockSignature: messageBlocks.map(b => b.type).join(",")
    onBlockSignatureChanged: syncBlockTypes()
    Component.onCompleted: syncBlockTypes()
    function syncBlockTypes() {
        if (!blockTypes) return
        let stable = 0
        while (stable < blockTypes.count && stable < messageBlocks.length
                && blockTypes.get(stable).type === messageBlocks[stable].type) stable++
        if (stable < blockTypes.count) blockTypes.remove(stable, blockTypes.count - stable)
        for (let i = stable; i < messageBlocks.length; i++) blockTypes.append({type: messageBlocks[i].type})
    }

    readonly property var toolCalls: root.messageData?.toolCalls ?? []
    readonly property int toolFoldThreshold: 5
    property bool toolsExpanded: false
    readonly property bool toolsFoldable: root.toolCalls.length > root.toolFoldThreshold
    readonly property var shownToolCalls: {
        if (!root.toolsFoldable || root.toolsExpanded) return root.toolCalls;
        return root.toolCalls.filter(c => c.state !== "done");
    }
    readonly property int foldedToolCount: root.toolCalls.length - root.shownToolCalls.length

    anchors.left: parent?.left
    anchors.right: parent?.right
    implicitHeight: columnLayout.anchors.topMargin + columnLayout.implicitHeight
    visible: !!messageData && (messageData.visibleToUser ?? true)
    height: visible ? implicitHeight : 0

    property real arrival: 1
    opacity: arrival
    transform: Translate { y: (1 - root.arrival) * 7 }
    ImpulseMove { id: enter; target: root; property: "arrival"; from: 0; to: 1; time: 195 }
    ListView.onAdd: if (Impulse.motion) enter.restart()
    ListView.onPooled: {
        enter.stop()
        arrival = 1
        copyIconTimer.stop()
        deleteConfirmTimer.stop()
        touchTools.stop()
        copyButton.activated = false
        deleteButton.activated = false
    }
    ListView.onReused: {
        arrival = 1
        toolsExpanded = false
        renderMarkdown = true
        enableMouseSelection = false
    }
    HoverHandler { id: hoverHandler }
    TapHandler {
        acceptedDevices: PointerDevice.TouchScreen | PointerDevice.Stylus
        onTapped: touchTools.restart()
    }
    Timer { id: touchTools; interval: 4500 }

    ColumnLayout {
        id: columnLayout
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.topMargin: root.isMechanical && root.isContinuation ? Impulse.textGap
            : root.isContinuation ? (root.compact ? Impulse.textGap : Impulse.tightGap)
            : root.turnSpacing
        spacing: root.contentSpacing

        ChatDivider { // Something about the conversation changed here
            Layout.fillWidth: true
            visible: root.isDivider
            text: root.messageData?.dividerText ?? ""
            icon: root.messageData?.dividerIcon ?? ""
        }

        RowLayout {
            visible: !root.isUser && !root.isContinuation && !root.isDivider
            Layout.fillWidth: true
            spacing: Impulse.iconGap
            Item {
                implicitWidth: 16
                implicitHeight: 18
                CustomIcon {
                    id: modelIcon
                    anchors.centerIn: parent
                    visible: root.isAssistant && !!source
                    width: 15
                    height: 15
                    source: Ai.models[root.messageData?.model]?.icon ?? ""
                    colorize: true
                    color: Impulse.accent
                }
                MaterialSymbol {
                    anchors.centerIn: parent
                    visible: !modelIcon.visible
                    iconSize: 16
                    color: Impulse.accent
                    text: root.isInterface ? "tune" : "neurology"
                }
            }
            ImpulseText {
                Layout.minimumWidth: 0
                Layout.maximumWidth: Math.max(0, root.width - 110)
                font.pixelSize: 13
                weight: 660
                color: Impulse.accent
                text: root.isAssistant ? (Ai.catalog.historicalName(root.messageData?.model) || Translation.tr("Assistant"))
                    : Translation.tr("Interface")
            }
            MaterialSymbol {
                visible: root.isInterface
                iconSize: 15
                color: Impulse.muted
                text: "visibility_off"
                HoverHandler { id: eye }
                StyledToolTip {
                    extraVisibleCondition: false
                    alternativeVisibleCondition: eye.hovered
                    text: Translation.tr("Not visible to model")
                }
            }
            ImpulseText {
                text: root.timeLabel
                font.pixelSize: 12
                color: Impulse.muted
                opacity: root.hovered ? 1 : 0
                Behavior on opacity { ImpulseMove { time: 130 } }
            }
            Item { Layout.fillWidth: true }
        }

        Loader { // Attached file
            Layout.fillWidth: true
            Layout.maximumWidth: root.textColumnWidth
            Layout.alignment: root.isUser ? Qt.AlignRight : Qt.AlignLeft
            active: (root.messageData?.localFilePath ?? "").length > 0
            visible: active
            sourceComponent: AttachedFileIndicator {
                filePath: root.messageData?.localFilePath ?? ""
                mimeType: root.messageData?.fileMimeType ?? ""
                canRemove: false
            }
        }

        Loader { // Reasoning / thinking
            Layout.fillWidth: true
            Layout.maximumWidth: root.textColumnWidth
            active: root.messageData?.hasReasoning ?? false
            visible: active
            sourceComponent: ReasoningBlock {
                messageData: root.messageData
                enableMouseSelection: root.enableMouseSelection
            }
        }

        Item { // Content, bubbled for the user and bare for everyone else
            id: contentWrapper
            Layout.fillWidth: true
            // A picture sent without a caption has nothing to put in a bubble, and
            // an empty one under the image reads as a failed send.
            visible: !root.isDivider
                && !(root.isUser && (root.messageData?.content ?? "").length === 0)
            implicitHeight: bubble.implicitHeight

            // The bubble can't be sized from the content column: that column is
            // anchored to the bubble, so its implicitWidth would depend on the very
            // width we're trying to derive and the layout collapses to nothing.
            // Measuring the unwrapped text separately breaks the cycle — contentWidth
            // of a NoWrap Text is the widest line.
            StyledText {
                id: userWidthProbe
                visible: false
                wrapMode: Text.NoWrap
                font.family: Appearance.font.family.reading
                textFormat: Text.PlainText
                font.pixelSize: 15
                text: root.isUser ? (root.messageData?.content ?? "") : ""
            }

            Rectangle {
                id: bubble
                x: root.isUser ? Math.max(0, parent.width - width) : 0
                width: root.isUser
                    // Ceil plus a few px of slack: contentWidth is fractional and
                    // the rendered block adds a little of its own, and being one
                    // pixel short wraps the last character onto its own line.
                    ? Math.max(48, Math.min(Math.ceil(userWidthProbe.contentWidth) + root.messagePadding * 2 + 6,
                        parent.width * 0.9))
                    : Math.min(parent.width, root.textColumnWidth)
                implicitHeight: messageContentColumnLayout.implicitHeight + (root.isUser ? root.messagePadding * 2 : 0)

                // The answer needs no container; the question is an aside and reads
                // better as a compact neutral bubble.
                color: root.isUser ? Impulse.surface : "transparent"
                radius: Impulse.cardRadius

                ColumnLayout {
                    id: messageContentColumnLayout
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: root.isUser ? root.messagePadding : 0
                    spacing: root.blockSpacing

                    Item {
                        Layout.fillWidth: true
                        implicitHeight: loadingIndicatorLoader.shown ? loadingIndicatorLoader.implicitHeight : 0
                        implicitWidth: loadingIndicatorLoader.implicitWidth
                        visible: implicitHeight > 0

                        Behavior on implicitHeight {
                            ImpulseMove { time: 160 }
                        }
                        FadeLoader {
                            id: loadingIndicatorLoader
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            // Nothing to show yet and still streaming: the answer is
                            // being composed. Reasoning has its own header, so this is
                            // only ever the silence before the first token.
                            // Defaults to "done" when there's no message at all: a
                            // pooled delegate holding nothing is not a turn that's
                            // still being written, and treating it as one left three
                            // pulsing dots running over the conversation.
                            shown: (root.messageData != null)
                                && (root.messageBlocks.length < 1)
                                && !(root.messageData.done ?? true)
                                && !(root.messageData.reasoningActive ?? false)
                            sourceComponent: TypingDots {
                                color: Impulse.accent
                            }
                        }
                    }
                    // Stream into existing delegates. Replacing the entire model
                    // on each token resets code wrapping and text selection.
                    ListModel { id: blockTypes }
                    Repeater {
                        model: blockTypes
                        delegate: DelegateChooser {
                            id: messageDelegate
                            role: "type"

                            DelegateChoice { roleValue: "code"; MessageCodeBlock {
                                required property int index
                                readonly property var block: root.messageBlocks[index] ?? ({})
                                renderMarkdown: root.renderMarkdown
                                enableMouseSelection: root.enableMouseSelection
                                segmentContent: block.content ?? ""
                                segmentLang: block.lang ?? ""
                                segmentFilename: block.filename ?? ""
                                messageData: root.messageData
                            } }
                            DelegateChoice { roleValue: "table"; MessageTableBlock {
                                required property int index
                                readonly property var block: root.messageBlocks[index] ?? ({})
                                renderMarkdown: root.renderMarkdown
                                enableMouseSelection: root.enableMouseSelection
                                segmentContent: block.content ?? ""
                                header: block.header ?? []
                                aligns: block.aligns ?? []
                                rows: block.rows ?? []
                                messageData: root.messageData
                            } }
                            DelegateChoice { roleValue: "quote"; MessageQuoteBlock {
                                required property int index
                                readonly property var block: root.messageBlocks[index] ?? ({})
                                renderMarkdown: root.renderMarkdown
                                enableMouseSelection: root.enableMouseSelection
                                segmentContent: block.content ?? ""
                                messageData: root.messageData
                            } }
                            DelegateChoice { roleValue: "text"; MessageTextBlock {
                                required property int index
                                readonly property var block: root.messageBlocks[index] ?? ({})
                                renderMarkdown: root.renderMarkdown
                                enableMouseSelection: root.enableMouseSelection
                                segmentContent: block.content ?? ""
                                messageData: root.messageData
                                done: root.messageData?.done ?? false
                                forceDisableChunkSplitting: /```\w*\n/.test(root.messageData?.content ?? "")
                            } }
                        }
                    }
                }
            }
        }

        Loader { // Shell command the model asked to run
            Layout.fillWidth: true
            Layout.maximumWidth: root.textColumnWidth
            Layout.topMargin: root.isMechanical ? 0 : 4
            active: (root.messageData?.commandState ?? "").length > 0
            visible: active
            sourceComponent: root.messageData?.completedPeers?.length ? commandGroup : singleCommand
            Component { id: commandGroup; CompletedCommands { owner: root.messageData } }
            Component {
                id: singleCommand
                MessageCommandBlock {
                    messageData: root.messageData
                    title: root.messageData?.commandTitle ?? ""
                    showPrompt: root.messageData?.commandShowPrompt ?? true
                }
            }
        }

        Loader { // A genuine multiple-choice question the model asked instead of guessing
            Layout.fillWidth: true
            Layout.maximumWidth: root.textColumnWidth
            Layout.topMargin: root.isMechanical ? 0 : 4
            active: (root.messageData?.askQuestions?.length ?? 0) > 0
            visible: active
            sourceComponent: MessageQuestionBlock {
                messageData: root.messageData
            }
        }

        // A long run of tool calls folds into one line. Claude Code can fire a
        // dozen in a turn, and twelve cards saying a thing went fine is a wall
        // between you and the answer. Anything that failed or is still running
        // stays out of the fold — those are the ones you'd have scrolled to find.
        ImpulseButton { // The fold
            Layout.fillWidth: true
            Layout.maximumWidth: root.textColumnWidth
            Layout.topMargin: 4
            visible: root.toolsFoldable
            implicitHeight: Impulse.compactHeight
            buttonRadius: Impulse.controlRadius
            colBackground: Impulse.surface
            colBackgroundHover: Impulse.raised
            onClicked: root.toolsExpanded = !root.toolsExpanded
            contentItem: RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                spacing: Impulse.iconGap
                MaterialSymbol {
                    iconSize: Appearance.font.pixelSize.normal
                    color: Impulse.muted
                    text: root.toolsExpanded ? "unfold_less" : "unfold_more"
                }
                StyledText {
                    Layout.fillWidth: true
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    color: Impulse.muted
                    elide: Text.ElideRight
                    text: root.toolsExpanded
                        ? Translation.tr("%1 steps — collapse").arg(root.toolCalls.length)
                        : (root.foldedToolCount === root.toolCalls.length
                            ? Translation.tr("%1 steps, all fine — show").arg(root.toolCalls.length)
                            : Translation.tr("%1 more steps that went fine — show").arg(root.foldedToolCount))
                }
            }
        }

        // Claude Code's tools, drawn as the same block. It runs several in one
        // turn under its own permission system, so these report rather than ask.
        Repeater {
            model: ScriptModel {
                values: root.shownToolCalls
            }

            delegate: MessageCommandBlock {
                required property var modelData
                Layout.fillWidth: true
                Layout.maximumWidth: root.textColumnWidth
                Layout.topMargin: root.isMechanical ? 2 : 4
                messageData: root.messageData
                approvable: false
                title: modelData.tool
                showPrompt: modelData.tool === "Bash"
                commandState: modelData.state
                commandText: modelData.text
                output: modelData.output
                // Its permission prompt lives in the CLI and can't be answered
                // from here, so the only useful thing to say is how to get past it.
                verdict: modelData.state === "denied"
                    ? Translation.tr("Claude Code asked for permission, and its prompt can't be answered from the sidebar. Shift+Tab to Yolo lets it run without asking.")
                    : ""
            }
        }

        Flow { // Annotations
            visible: root.messageData?.annotationSources?.length > 0
            spacing: Impulse.iconGap
            Layout.fillWidth: true
            Layout.maximumWidth: root.textColumnWidth
            Layout.alignment: Qt.AlignLeft

            Repeater {
                model: ScriptModel {
                    values: root.messageData?.annotationSources || []
                }
                delegate: AnnotationSourceButton {
                    required property var modelData
                    displayText: modelData.text
                    url: modelData.url
                }
            }
        }

        Flow { // Search queries
            visible: root.messageData?.searchQueries?.length > 0
            spacing: Impulse.iconGap
            Layout.fillWidth: true
            Layout.maximumWidth: root.textColumnWidth
            Layout.alignment: Qt.AlignLeft

            Repeater {
                model: ScriptModel {
                    values: root.messageData?.searchQueries || []
                }
                delegate: SearchQueryButton {
                    required property var modelData
                    query: modelData
                    busy: (root.messageData?.pendingToolQueries ?? []).includes(modelData)
                }
            }
        }

        Item {
            Layout.fillWidth: true
            visible: !root.isMechanical && !root.isDivider && !root.messageData?.functionName
            implicitHeight: Impulse.compactHeight
            clip: true
            // Keep a stable target under the pointer while the actions appear.
            ImpulseText {
                visible: root.isUser
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: root.timeLabel
                color: Impulse.muted
                font.pixelSize: 12
                opacity: 1 - actionRow.opacity
            }
            RowLayout {
                id: actionRow
                x: root.isUser ? Math.max(0, parent.width - width) : 0
                opacity: root.hovered ? 1 : 0
                enabled: root.hovered
                spacing: root.width < 370 ? Impulse.textGap : Impulse.tightGap
                transform: Translate { y: 3 * (1 - actionRow.opacity) }
                Behavior on opacity { ImpulseMove { time: root.hovered ? 135 : 180 } }

                AiMessageControlButton {
                    id: copyButton
                    buttonIcon: activated ? "inventory" : "content_copy"
                    onClicked: {
                        Quickshell.clipboardText = root.messageData?.content
                        copyButton.activated = true
                        copyIconTimer.restart()
                    }
                    Timer {
                        id: copyIconTimer
                        interval: 1500
                        onTriggered: copyButton.activated = false
                    }
                    StyledToolTip { text: Translation.tr("Copy") }
                }

                AiMessageControlButton {
                    id: regenButton
                    buttonIcon: "refresh"
                    visible: root.isAssistant
                    enabled: Ai.conversationIdle
                    onClicked: Ai.regenerateById(root.modelData)
                    StyledToolTip { text: Translation.tr("Regenerate") }
                }

                // Which attempt you're looking at. Only there once there's more
                // than one, so a single answer carries no chrome for a choice
                // that doesn't exist.
                RowLayout {
                    visible: root.messageData?.hasVariants ?? false
                    enabled: Ai.conversationIdle
                    Layout.leftMargin: 2
                    Layout.rightMargin: 2
                    spacing: 0

                    AiMessageControlButton {
                        implicitWidth: 24
                        buttonIcon: "chevron_left"
                        enabled: (root.messageData?.variantIndex ?? 0) > 0
                        onClicked: Ai.selectVariant(root.modelData, root.messageData.variantIndex - 1)
                        StyledToolTip { text: Translation.tr("Previous answer") }
                    }

                    StyledText {
                        Layout.alignment: Qt.AlignVCenter
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        font.family: Appearance.font.family.monospace
                        color: Impulse.muted
                        text: `${(root.messageData?.variantIndex ?? 0) + 1}/${root.messageData?.variantCount ?? 1}`
                    }

                    AiMessageControlButton {
                        implicitWidth: 24
                        buttonIcon: "chevron_right"
                        enabled: (root.messageData?.variantIndex ?? 0) < (root.messageData?.variantCount ?? 1) - 1
                        onClicked: Ai.selectVariant(root.modelData, root.messageData.variantIndex + 1)
                        StyledToolTip { text: Translation.tr("Next answer") }
                    }
                }

                AiMessageControlButton {
                    id: editButton
                    enabled: !!root.messageData?.done && !!root.messageData?.content && Ai.conversationIdle
                    buttonIcon: "edit"
                    onClicked: root.editRequested(root.modelData)
                    StyledToolTip { text: Translation.tr("Edit") }
                }

                AiMessageControlButton {
                    id: toggleMarkdownButton
                    activated: !root.renderMarkdown
                    buttonIcon: "code"
                    onClicked: root.renderMarkdown = !root.renderMarkdown
                    StyledToolTip { text: Translation.tr("View Markdown source") }
                }

                AiMessageControlButton {
                    id: selectButton
                    activated: root.enableMouseSelection
                    buttonIcon: "text_select_start"
                    onClicked: root.enableMouseSelection = !root.enableMouseSelection
                    StyledToolTip { text: Translation.tr("Select text with the mouse") }
                }

                AiMessageControlButton {
                    id: deleteButton
                    destructive: true
                    enabled: Ai.conversationIdle
                    buttonIcon: activated ? "delete_forever" : "delete"
                    onClicked: {
                        if (activated) {
                            Ai.removeMessageById(root.modelData);
                        } else {
                            activated = true;
                            deleteConfirmTimer.restart();
                        }
                    }
                    Timer {
                        id: deleteConfirmTimer
                        interval: 2000
                        onTriggered: deleteButton.activated = false
                    }
                    StyledToolTip {
                        text: deleteButton.activated ? Translation.tr("Click again to confirm delete") : Translation.tr("Delete message")
                    }
                }
            }
        }
    }
}
