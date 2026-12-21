import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import qs.modules.ii.sidebarLeft.aiChat
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

Item {
    id: root
    implicitWidth: 864
    Layout.fillWidth: true
    Layout.minimumWidth: 0
    focus: true

    property real padding: Impulse.gap
    property string commandPrefix: "/"

    // Read by SidebarLeft before it drops this tree to reclaim the memory. What
    // the Ai singleton knows about — a turn in flight, a queued message — it
    // checks for itself; this is the part only the UI knows, which is whether
    // there's something typed that hasn't been sent.
    readonly property bool composerBusy: editor.shown || messageInputField.text.length > 0

    readonly property bool chatIsEmpty: Ai.messageIDs.length === 0
    readonly property bool sheetOpen: editor.shown || shortcutSheet.shown || chatSettingsPanel.shown || chatListPanel.shown
    readonly property bool pickerOpen: modelPickerPopup.isOpen || functionsPopup.isOpen || attachmentPicker.isOpen
    readonly property real popupAnchor: inputWrapper.y + columnLayout.y

    function focusComposer() {
        if (GlobalStates.sidebarLeftOpen && !root.sheetOpen && !root.pickerOpen)
            messageInputField.forceActiveFocus()
    }
    function focusSheet(sheet) {
        if (sheet.shown) {
            closePickers()
            sheet.forceActiveFocus(Qt.PopupFocusReason)
        } else Qt.callLater(root.focusComposer)
    }
    function manageProviders() {
        if (editor.shown) return
        if (shortcutSheet.shown) shortcutSheet.shown = false
        if (chatListPanel.shown) chatListPanel.close()
        if (chatSettingsPanel.shown) chatSettingsPanel.close()
        modelPickerPopup.open(true)
    }
    function closePickers() {
        modelPickerPopup.close()
        functionsPopup.close()
        attachmentPicker.close()
    }
    function startChat() {
        if (!Ai.canSwitchChat) return
        Ai.newChat()
        root.focusComposer()
    }

    property var suggestionQuery: ""
    property var suggestionList: []

    // Closing the sidebar with a sheet up used to leave it up: reopening
    // landed you back on the shortcut cheatsheet or settings instead of your
    // conversation, because nothing ever told these panels the window went
    // away. They're transient chrome, not state worth restoring.
    Connections {
        target: GlobalStates
        function onSidebarLeftOpenChanged() {
            if (GlobalStates.sidebarLeftOpen) {
                if (editor.shown) return
                Qt.callLater(root.focusComposer)
                return
            }
            shortcutSheet.shown = false;
            if (chatSettingsPanel.shown) chatSettingsPanel.close();
            if (chatListPanel.shown) chatListPanel.close();
            root.closePickers()
            header.expanded = false
        }
    }

    Component.onCompleted: {
        messageInputField.restoreDraft()
        Qt.callLater(root.focusComposer)
    }

    Keys.onPressed: event => {
        if (editor.shown) {
            if (event.key === Qt.Key_Escape) {
                editor.close()
                event.accepted = true
            }
            return
        }
        // Escape turns down a command waiting on you, before it means "close a
        // popup" — a request for permission is the thing most worth being able
        // to refuse without reaching for the mouse.
        if (event.key === Qt.Key_Escape && messageInputField.text.length === 0
            && !chatListPanel.shown && !chatSettingsPanel.shown && !shortcutSheet.shown
            && !root.pickerOpen
            && Ai.rejectPendingCommand()) {
            event.accepted = true;
            return;
        }
        // Escape closes any open popup
        if (event.key === Qt.Key_Escape) {
            if (shortcutSheet.shown) { shortcutSheet.shown = false; event.accepted = true; return; }
            if (chatSettingsPanel.shown) { chatSettingsPanel.close(); event.accepted = true; return; }
            if (chatListPanel.shown) { chatListPanel.close(); event.accepted = true; return; }
            if (root.pickerOpen) { root.closePickers(); event.accepted = true; return; }
        }
        // Ctrl+K opens history straight into the search box
        if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_K) {
            if (chatListPanel.shown) chatListPanel.close()
            else {
                if (chatSettingsPanel.shown) chatSettingsPanel.close()
                shortcutSheet.shown = false
                root.closePickers()
                chatListPanel.open(true)
            }
            event.accepted = true;
            return;
        }
        if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_M) {
            if (!root.sheetOpen) modelPickerPopup.toggle();
            event.accepted = true;
            return;
        }
        // Ctrl+, for settings: the convention nearly every app uses, so it's
        // worth honouring even though the gear icon already reaches the same
        // panel.
        if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_Comma) {
            if (chatListPanel.shown) chatListPanel.close()
            shortcutSheet.shown = false
            root.closePickers()
            chatSettingsPanel.shown ? chatSettingsPanel.close() : chatSettingsPanel.open()
            event.accepted = true;
            return;
        }
        if (chatListPanel.shown || chatSettingsPanel.shown || root.pickerOpen) return
        // Ctrl+Shift+C copies the last answer without reaching for the mouse to
        // hover the message and find its copy button.
        if ((event.modifiers & Qt.ControlModifier) && (event.modifiers & Qt.ShiftModifier)
                && event.key === Qt.Key_C) {
            const last = Ai.lastAssistantMessage();
            if (last) {
                Quickshell.clipboardText = last.rawContent;
                // Keyed so mashing the shortcut collapses to one line instead of
                // stacking — the same reasoning as the temperature divider.
                Ai.addDivider(Translation.tr("Copied last answer to clipboard"), "content_copy", false, "copy-last");
            }
            event.accepted = true;
            return;
        }
        // F1 as well as Ctrl+/: on a Cyrillic layout the slash key doesn't report
        // as Key_Slash, so the shortcut for finding out what the keyboard does
        // would itself have been unreachable for anyone not typing in English.
        if (event.key === Qt.Key_F1
            || ((event.modifiers & Qt.ControlModifier)
                && (event.key === Qt.Key_Slash || event.key === Qt.Key_Question))) {
            shortcutSheet.shown = !shortcutSheet.shown;
            event.accepted = true;
            return;
        }
        if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_E) {
            // Put the last question back in the box to reword. The original stays
            // in the transcript — this is a starting point, not an edit in place.
            const last = Ai.lastUserMessage();
            if (last) {
                messageInputField.text = last.rawContent;
                messageInputField.cursorPosition = messageInputField.text.length;
                messageInputField.forceActiveFocus();
            }
            event.accepted = true;
            return;
        }
        if (root.sheetOpen) return
        if (event.modifiers === Qt.NoModifier) {
            if (event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown) {
                messageListView.page(event.key);
                event.accepted = true;
            }
        }
        if ((event.modifiers & Qt.ControlModifier) && (event.modifiers & Qt.ShiftModifier) && event.key === Qt.Key_O) {
            root.startChat();
            event.accepted = true;
        }
        // Ctrl+1..9 to switch models
        if ((event.modifiers & Qt.ControlModifier) && !(event.modifiers & Qt.ShiftModifier)) {
            const num = event.key - Qt.Key_1;
            if (num >= 0 && num < 9 && num < Ai.modelList.length) {
                Ai.setModel(Ai.modelList[num]);
                event.accepted = true;
            }
        }
    }

    property var allCommands: [
        {
            name: "attach",
            description: Translation.tr("Attach a file (image, PDF, text, code, etc.). Supported by Gemini (full), OpenAI and Anthropic (images). Usage: /attach /path/to/file"),
            execute: args => {
                const path = args.join(" ").trim()
                if (path) Ai.attachFile(path)
                else attachmentPicker.open()
            }
        },
        {
            name: "model",
            description: Translation.tr("Choose model"),
            execute: args => {
                if (args.length === 0 || !args[0]) {
                    modelPickerPopup.open();
                    return;
                }
                const needle = args.join(" ").trim()
                const matches = Ai.modelList.filter(id => Ai.models[id].model === needle
                    || Ai.models[id].name.toLowerCase() === needle.toLowerCase())
                const match = Ai.modelList.includes(needle) ? needle : matches.length === 1 ? matches[0] : ""
                if (match && Ai.catalog.ready(Ai.models[match])) Ai.setModel(match)
                else modelPickerPopup.open(false, needle)
            }
        },
        {
            name: "tool",
            description: Translation.tr("Set the tool to use for the model."),
            execute: args => {
                // console.log(args)
                if (args.length == 0 || args[0] == "get") {
                    Ai.addMessage(Translation.tr("Usage: %1tool TOOL_NAME").arg(root.commandPrefix), Ai.interfaceRole);
                } else {
                    const tool = args[0];
                    const switched = Ai.setTool(tool);
                    if (switched) {
                        Ai.addMessage(Translation.tr("Tool set to: %1").arg(tool), Ai.interfaceRole);
                    }
                }
            }
        },
        {
            name: "prompt",
            description: Translation.tr("Set the system prompt for the model."),
            execute: args => {
                if (args.length === 0 || args[0] === "get") {
                    Ai.printPrompt();
                    return;
                }
                Ai.loadPrompt(args.join(" ").trim());
            }
        },
        {
            name: "style",
            description: Translation.tr("How answers should read: code, plain, terse, ctf or custom"),
            execute: args => {
                const wanted = (args[0] ?? "").toLowerCase();
                if (wanted.length === 0) {
                    const lines = Ai.promptProfiles.map(p =>
                        `${p.id === Ai.promptProfile ? "**→ " : "- "}${p.name}${p.id === Ai.promptProfile ? "**" : ""} (\`${p.id}\`) — ${p.summary}`);
                    Ai.addMessage(Translation.tr("Answer styles:\n\n%1").arg(lines.join("\n")), Ai.interfaceRole);
                    return;
                }
                if (!Ai.promptProfiles.some(p => p.id === wanted)) {
                    Ai.addMessage(Translation.tr("Unknown style: '%1'. One of: %2")
                        .arg(wanted).arg(Ai.promptProfiles.map(p => p.id).join(", ")), Ai.interfaceRole);
                    return;
                }
                Ai.setPromptProfile(wanted);
            }
        },
        {
            name: "yolo",
            description: Translation.tr("Auto-approve ALL AI shell commands, including dangerous ones (risky!). Usage: /yolo on|off"),
            execute: args => {
                if (args[0] === "on") Ai.setYolo(true);
                else if (args[0] === "off") Ai.setYolo(false);
                else Ai.addMessage(Ai.permissionMode === "yolo"
                    ? Translation.tr("Yolo mode is ON. Disable with /yolo off")
                    : Translation.tr("Yolo mode is off. Enable with /yolo on (risky!)"), Ai.interfaceRole);
            }
        },
        {
            name: "settings",
            description: Translation.tr("Open the assistant settings: permission mode, temperature, API keys, export"),
            execute: () => {
                chatSettingsPanel.open();
            }
        },
        {
            name: "mode",
            description: Translation.tr("How much runs without asking: plan, default, auto or yolo (Shift+Tab cycles)"),
            execute: args => {
                const wanted = (args[0] ?? "").toLowerCase();
                if (wanted.length === 0) {
                    const lines = Ai.permissionModes.map(m =>
                        `${m.id === Ai.permissionMode ? "**→ " : "- "}${m.name}${m.id === Ai.permissionMode ? "**" : ""} — ${m.hint}`);
                    Ai.addMessage(Translation.tr("Permission modes (Shift+Tab cycles):\n\n%1").arg(lines.join("\n")), Ai.interfaceRole);
                    return;
                }
                if (!Ai.permissionModes.some(m => m.id === wanted)) {
                    Ai.addMessage(Translation.tr("Unknown mode: '%1'. One of: %2")
                        .arg(wanted).arg(Ai.permissionModes.map(m => m.id).join(", ")), Ai.interfaceRole);
                    return;
                }
                Ai.setPermissionMode(wanted);
            }
        },
        {
            name: "key",
            description: Translation.tr("Set API key"),
            execute: args => {
                if (args[0] == "get") {
                    Ai.printApiKey();
                } else {
                    Ai.setApiKey(args[0]);
                }
            }
        },
        {
            name: "save",
            description: Translation.tr("Save chat"),
            execute: args => {
                const joinedArgs = args.join(" ");
                if (joinedArgs.trim().length == 0) {
                    Ai.addMessage(Translation.tr("Usage: %1save CHAT_NAME").arg(root.commandPrefix), Ai.interfaceRole);
                    return;
                }
                Ai.saveChat(joinedArgs);
            }
        },
        {
            name: "load",
            description: Translation.tr("Load chat"),
            execute: args => {
                const joinedArgs = args.join(" ");
                if (joinedArgs.trim().length == 0) {
                    Ai.addMessage(Translation.tr("Usage: %1load CHAT_NAME").arg(root.commandPrefix), Ai.interfaceRole);
                    return;
                }
                Ai.loadChat(joinedArgs);
            }
        },
        {
            name: "chats",
            description: Translation.tr("Open the chat history panel (Ctrl+K)"),
            execute: () => {
                chatListPanel.open(true);
            }
        },
        {
            name: "density",
            description: Translation.tr("Message spacing: compact or spacious. Usage: /density compact"),
            execute: args => {
                const mode = (args[0] ?? "").toLowerCase();
                if (mode === "compact") Ai.setCompactMessages(true);
                else if (mode === "spacious") Ai.setCompactMessages(false);
                else if (mode.length === 0) Ai.setCompactMessages(!Ai.compactMessages);
                else {
                    Ai.addMessage(Translation.tr("Usage: %1density [compact|spacious]").arg(root.commandPrefix), Ai.interfaceRole);
                    return;
                }
                Ai.addDivider(Ai.compactMessages ? Translation.tr("Compact spacing")
                    : Translation.tr("Spacious spacing"), "density_medium", false, "density");
            }
        },
        {
            name: "new",
            description: Translation.tr("Start a new chat (the current one stays in history)"),
            execute: () => {
                Ai.newChat();
            }
        },
        {
            name: "clear",
            description: Translation.tr("Discard this chat (deletes it, unlike /new)"),
            execute: () => {
                Ai.discardCurrentChat();
            }
        },
        {
            name: "copy",
            description: Translation.tr("Copy last AI response to clipboard"),
            execute: () => {
                const ids = Ai.messageIDs;
                for (let i = ids.length - 1; i >= 0; i--) {
                    const msg = Ai.messageByID[ids[i]];
                    if (msg && msg.role === "assistant" && msg.rawContent && msg.rawContent.length > 0) {
                        Quickshell.clipboardText = msg.rawContent;
                        Ai.addMessage(Translation.tr("Last response copied to clipboard ✓"), Ai.interfaceRole);
                        return;
                    }
                }
                Ai.addMessage(Translation.tr("No AI response to copy"), Ai.interfaceRole);
            }
        },
        {
            name: "stop",
            description: Translation.tr("Stop all running AI processes"),
            execute: () => {
                Ai.abortAll();
                Ai.addMessage(Translation.tr("All AI processes stopped"), Ai.interfaceRole);
            }
        },
        {
            name: "addlocal",
            description: Translation.tr("Add a local model. Usage: /addlocal MODEL [ENDPOINT]\nDefaults: Ollama (localhost:11434). For LM Studio use /addlocal MODEL http://localhost:1234/v1/chat/completions"),
            execute: args => {
                if (args.length === 0) {
                    Ai.addMessage(Translation.tr("**Usage:** `/addlocal MODEL_NAME [ENDPOINT]`\n\n**Examples:**\n- `/addlocal llama3.3` — Ollama (default)\n- `/addlocal deepseek-r1:32b` — Ollama with tag\n- `/addlocal my-model http://localhost:1234/v1/chat/completions` — LM Studio\n- `/addlocal model http://192.168.1.10:8000/v1/chat/completions` — Remote vLLM"), Ai.interfaceRole);
                    return;
                }
                const modelName = args[0];
                const endpoint = args.length > 1 ? args[1] : "";
                Ai.addLocalModel(modelName, endpoint, modelName);
            }
        },
        {
            name: "export",
            description: Translation.tr("Export chat to markdown file in Downloads"),
            execute: () => {
                Ai.exportChat();
            }
        },
        {
            name: "temp",
            description: Translation.tr("Set temperature (randomness) of the model. Values range between 0 to 2 for Gemini, 0 to 1 for other models. Default is 0.5."),
            execute: args => {
                if (args.length == 0 || args[0] == "get") {
                    Ai.printTemperature();
                    return;
                }
                const temp = parseFloat(args[0]);
                if (isNaN(temp)) {
                    Ai.addMessage(Translation.tr("Invalid temperature: '%1'. Must be a number in [0, 2].").arg(args[0]), Ai.interfaceRole);
                    return;
                }
                if (temp < 0 || temp > 2) {
                    Ai.addMessage(Translation.tr("Temperature %1 out of range. Must be in [0, 2].").arg(temp), Ai.interfaceRole);
                    return;
                }
                Ai.setTemperature(temp, true);
            }
        },
        {
            name: "test",
            description: Translation.tr("Markdown test"),
            execute: () => {
                Ai.addMessage(`
## ✏️ Markdown test
### Formatting

- *Italic*, \`Monospace\`, **Bold**, [Link](https://example.com)
- Arch lincox icon <img src="${Quickshell.shellPath("assets/icons/arch-symbolic.svg")}" height="${Appearance.font.pixelSize.small}"/>

### Table

Quickshell vs AGS/Astal

|                          | Quickshell       | AGS/Astal         |
|--------------------------|------------------|-------------------|
| UI Toolkit               | Qt               | Gtk3/Gtk4         |
| Language                 | QML              | Js/Ts/Lua         |
| Reactivity               | Implied          | Needs declaration |
| Widget placement         | Mildly difficult | More intuitive    |
| Bluetooth & Wifi support | ❌               | ✅                |
| No-delay keybinds        | ✅               | ❌                |
| Development              | New APIs         | New syntax        |

### Code block

Just a hello world...

\`\`\`cpp
#include <bits/stdc++.h>
// This is intentionally very long to test scrolling
const std::string GREETING = \"UwU\";
int main(int argc, char* argv[]) {
    std::cout << GREETING;
}
\`\`\`

### LaTeX


Inline w/ dollar signs: $\\frac{1}{2} = \\frac{2}{4}$

Inline w/ double dollar signs: $$\\int_0^\\infty e^{-x^2} dx = \\frac{\\sqrt{\\pi}}{2}$$

Inline w/ backslash and square brackets \\[\\int_0^\\infty \\frac{1}{x^2} dx = \\infty\\]

Inline w/ backslash and round brackets \\(e^{i\\pi} + 1 = 0\\)
`, Ai.interfaceRole);
            }
        },
    ]

    function handleInput(inputText) {
        if (inputText.startsWith(root.commandPrefix)) {
            // Handle special commands
            const parts = inputText.trim().split(/\s+/);
            const command = parts[0].substring(root.commandPrefix.length);
            const args = parts.slice(1);
            const commandObj = root.allCommands.find(cmd => cmd.name === command);
            if (commandObj) {
                commandObj.execute(args);
            } else {
                Ai.addMessage(Translation.tr("Unknown command: ") + command, Ai.interfaceRole);
            }
        } else {
            // Queues instead of sending if an answer is still streaming; a slash
            // command above is deliberately not queued, since those act on the
            // shell rather than on the conversation.
            Ai.queueUserMessage(inputText);
        }

        // Always scroll to bottom when user sends a message
        messageListView.resume();
    }

    Connections {
        target: Ai
        function onCurrentChatIdChanged() { messageListView.resume() }
        function onChatOpened() {
            messageInputField.restoreDraft()
            messageListView.resume()
        }
        function onCommandRequested(text) {
            root.handleInput(text);
        }
    }

    MouseArea {
        anchors.fill: parent
        opacity: root.pickerOpen ? 1 : 0
        Behavior on opacity { ImpulseMove { time: root.pickerOpen ? 155 : 110 } }
        visible: root.pickerOpen || opacity > 0
        enabled: root.pickerOpen
        z: 999
        hoverEnabled: true
        onWheel: event => event.accepted = true
        onClicked: root.closePickers()
        Rectangle { anchors.fill: parent; color: "#38000000" }
    }

    MessageEditor {
        id: editor
        anchors.fill: parent
        z: 905
        onDismissed: Qt.callLater(root.focusComposer)
    }

    ShortcutSheet {
        id: shortcutSheet
        anchors.fill: parent
        z: 901
        onShownChanged: root.focusSheet(this)
    }

    ChatListPanel {
        id: chatListPanel
        anchors.fill: parent
        z: 900
        onShownChanged: root.focusSheet(this)
    }

    ChatSettingsPanel {
        id: chatSettingsPanel
        onProvidersRequested: root.manageProviders()
        anchors.fill: parent
        z: 901
        onShownChanged: root.focusSheet(this)
    }

    ModelPicker {
        id: modelPickerPopup
        onOpening: root.closePickers()
        onDismissed: Qt.callLater(root.focusComposer)
    }
    ChatTools {
        id: functionsPopup
        anchorY: root.popupAnchor
        onOpening: root.closePickers()
        onDismissed: Qt.callLater(root.focusComposer)
        onShortcutsRequested: shortcutSheet.shown = true
    }
    AttachmentPicker {
        id: attachmentPicker
        anchorY: root.popupAnchor
        onOpening: root.closePickers()
        onDismissed: Qt.callLater(root.focusComposer)
    }

    Process {
        id: decodeImageAndAttachProc
        property string imageDecodePath: Directories.cliphistDecode
        property string imageDecodeFileName: "image"
        property string imageDecodeFilePath: `${imageDecodePath}/${imageDecodeFileName}`
        function handleEntry(entry: string) {
            imageDecodeFileName = parseInt(entry.match(/^(\d+)\t/)[1]);
            decodeImageAndAttachProc.exec(["bash", "-c", `[ -f ${imageDecodeFilePath} ] || echo '${StringUtils.shellSingleQuoteEscape(entry)}' | ${Cliphist.cliphistBinary} decode > '${imageDecodeFilePath}'`]);
        }
        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0) {
                Ai.attachFile(imageDecodeFilePath);
            } else {
                console.error("[AiChat] Failed to decode image in clipboard content");
            }
        }
    }

    ColumnLayout {
        id: columnLayout
        anchors {
            fill: parent
            margins: root.padding
            topMargin: 0
        }
        spacing: Impulse.gap
        enabled: !root.sheetOpen

        ChatHeader {
            id: header
            Layout.fillWidth: true
            onHistoryRequested: chatListPanel.open(true)
            onSettingsRequested: chatSettingsPanel.open()
            onNewRequested: root.startChat()
        }
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 0

            ScrollEdgeFade {
                z: 1
                target: messageListView
                color: Impulse.base
                vertical: true
            }

            ChatTranscript {
                id: messageListView
                anchors.fill: parent
                clip: true
                spacing: 0

                // Pre-render off-screen items for smoother scrolling
                cacheBuffer: Math.min(480, Math.max(160, height * 0.55))
                reuseItems: true

                // Delegates own their entrance. Batched inserts can interrupt
                // a ListView.add transition before opacity reaches its target.
                removeDisplaced: Transition {
                    ImpulseMove { property: "y"; time: 185 }
                }
                model: ScriptModel {
                    values: Ai.messageIDs.filter(id => {
                        const message = Ai.messageByID[id];
                        // A null message must not become a row. This is the same
                        // hole the delegate had: `undefined ?? true` is true, so an
                        // id with nothing behind it stayed in the model and got a
                        // delegate that rendered as a ghost "Interface" line.
                        return message != null && (message.visibleToUser ?? true);
                    })
                }
                delegate: AiMessage {
                    required property int index
                    messageIndex: index
                    messageData: Ai.messageByID[modelData] ?? null
                    // The model list contains visible rows only. Hidden tool
                    // results must not start another author block.
                    readonly property var previous: index > 0
                        ? Ai.messageByID[messageListView.model.values[index - 1]] : null
                    isContinuation: isAssistant && previous?.role === "assistant"
                        && (messageData?.responseGroup
                            ? messageData.responseGroup === previous.responseGroup
                            : !!previous.functionName && previous.model === messageData?.model)

                    onEditRequested: id => editor.open(id)
                }
            }

            Loader {
                anchors.fill: parent
                active: root.chatIsEmpty
                sourceComponent: ChatWelcome {
                    onProvidersRequested: root.manageProviders()
                    composing: root.composerBusy || !!Ai.pendingFilePath
                    onShortcutsRequested: shortcutSheet.shown = true
                    onPicked: prompt => {
                        messageInputField.text = prompt
                        messageInputField.cursorPosition = messageInputField.length
                        root.focusComposer()
                    }
                }
            }

            ScrollToBottomButton {
                z: 3
                target: messageListView
            }
        }

        ChatCompletions {
            id: suggestions
            Layout.fillWidth: true
            limit: Math.max(65, Math.min(252, root.height * 0.31))
            options: root.suggestionList
            onPicked: command => {
                messageInputField.text = command + " "
                messageInputField.cursorPosition = messageInputField.length
                root.focusComposer()
            }
        }
        QueuedMessagesBar { Layout.fillWidth: true }
        Rectangle {
            id: inputWrapper
            Layout.fillWidth: true
            color: Impulse.card
            radius: Impulse.panelRadius
            border.color: messageInputField.activeFocus ? Qt.alpha(Impulse.accent, 0.54) : Impulse.line
            Behavior on border.color { ColorAnimation { duration: Impulse.ms(155) } }
            implicitHeight: inputColumn.implicitHeight + Impulse.panelInset
            clip: true
            Behavior on implicitHeight { ImpulseMove { time: 145 } }

            ColumnLayout {
                id: inputColumn
                anchors.fill: parent
                anchors.margins: Impulse.gap
                spacing: Impulse.tightGap
                AttachedFileIndicator {
                    Layout.fillWidth: true
                    filePath: Ai.pendingFilePath
                    mimeType: Ai.pendingFileMime
                    onRemove: Ai.clearAttachment()
                }

                ScrollView {
                    id: inputScrollView
                    Layout.fillWidth: true
                    Layout.minimumHeight: 38
                    Layout.preferredHeight: Math.min(Math.max(48, root.height * 0.32), messageInputField.implicitHeight)
                    Layout.fillHeight: true
                    contentWidth: availableWidth
                    clip: true
                    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                    ScrollBar.vertical.policy: ScrollBar.AsNeeded

                    StyledTextArea {
                        id: messageInputField
                        wrapMode: TextArea.Wrap
                        textFormat: TextEdit.PlainText
                        padding: Impulse.gap
                        color: Impulse.ink
                        selectedTextColor: Impulse.warmInk
                        selectionColor: Impulse.warm
                        font.pixelSize: 15
                        placeholderTextColor: Impulse.muted
                        placeholderText: Ai.isGenerating ? Translation.tr("Queue a follow-up…") : Translation.tr("Message the assistant…")
                        Accessible.name: placeholderText
                        background: null
                        focus: true

                        // Chat history navigation (Up/Down when suggestions popup is not visible).
                        // _historyIndex: -1 means "not navigating, current text is the user's live draft".
                        // 0..n-1 walks backwards through prior user messages (0 = most recent).
                        property int _historyIndex: -1
                        property string _historyDraft: ""

                        function _userPromptHistory() {
                            const ids = Ai.messageIDs || [];
                            const out = [];
                            for (let i = ids.length - 1; i >= 0; i--) {
                                const m = Ai.messageByID ? Ai.messageByID[ids[i]] : null;
                                if (m && m.role === "user" && typeof m.content === "string" && m.content.length > 0) {
                                    out.push(m.content);
                                }
                            }
                            return out;
                        }

                        function _resetHistoryNav() {
                            _historyIndex = -1;
                            _historyDraft = "";
                        }

                        function restoreDraft() {
                            _resetHistoryNav()
                            text = Ai.composerDrafts[Ai.currentChatId] ?? ""
                            cursorPosition = text.length
                        }

                        onTextChanged: {
                            Ai.rememberDraft(text)
                            // Handle suggestions
                            if (!messageInputField.text.startsWith(root.commandPrefix)) {
                                root.suggestionQuery = "";
                                root.suggestionList = [];
                                return;
                            } else if (messageInputField.text.startsWith(`${root.commandPrefix}model`)) {
                                root.suggestionQuery = messageInputField.text.slice(6).trim().toLowerCase()
                                root.suggestionList = Ai.modelList.filter(id => {
                                    const model = Ai.models[id]
                                    return [id, model.model, model.name, model.providerName].some(value => value.toLowerCase().includes(root.suggestionQuery))
                                }).map(id => ({
                                    name: root.commandPrefix + "model " + id,
                                    displayName: Ai.models[id].name,
                                    description: Ai.models[id].providerName + " · " + Ai.models[id].model
                                }))
                            } else if (messageInputField.text.startsWith(`${root.commandPrefix}prompt`)) {
                                root.suggestionQuery = messageInputField.text.split(" ")[1] ?? "";
                                const promptFileResults = Fuzzy.go(root.suggestionQuery, Ai.promptFiles.map(file => {
                                    return {
                                        name: Fuzzy.prepare(file),
                                        obj: file
                                    };
                                }), {
                                    all: true,
                                    key: "name"
                                });
                                root.suggestionList = promptFileResults.map(file => {
                                    return {
                                        name: `${root.commandPrefix}prompt ${file.target}`,
                                        displayName: `${FileUtils.trimFileExt(FileUtils.fileNameForPath(file.target))}`,
                                        description: Translation.tr("Load prompt from %1").arg(file.target)
                                    };
                                });
                            } else if (messageInputField.text.startsWith(`${root.commandPrefix}save`)) {
                                root.suggestionQuery = messageInputField.text.split(" ").slice(1).join(" ");
                                const promptFileResults = Fuzzy.go(root.suggestionQuery, Ai.savedChats.map(title => {
                                    return {
                                        name: Fuzzy.prepare(title),
                                        obj: title
                                    };
                                }), {
                                    all: true,
                                    key: "name"
                                });
                                root.suggestionList = promptFileResults.map(entry => {
                                    const chatName = entry.target;
                                    return {
                                        name: `${root.commandPrefix}save ${chatName}`,
                                        displayName: `${chatName}`,
                                        description: Translation.tr("Reuse the name %1").arg(chatName)
                                    };
                                });
                            } else if (messageInputField.text.startsWith(`${root.commandPrefix}load`)) {
                                root.suggestionQuery = messageInputField.text.split(" ").slice(1).join(" ");
                                const promptFileResults = Fuzzy.go(root.suggestionQuery, Ai.savedChats.map(title => {
                                    return {
                                        name: Fuzzy.prepare(title),
                                        obj: title
                                    };
                                }), {
                                    all: true,
                                    key: "name"
                                });
                                root.suggestionList = promptFileResults.map(entry => {
                                    const chatName = entry.target;
                                    return {
                                        name: `${root.commandPrefix}load ${chatName}`,
                                        displayName: `${chatName}`,
                                        description: Translation.tr("Open this chat")
                                    };
                                });
                            } else if (messageInputField.text.startsWith(`${root.commandPrefix}tool`)) {
                                root.suggestionQuery = messageInputField.text.split(" ")[1] ?? "";
                                const toolResults = Fuzzy.go(root.suggestionQuery, Ai.availableTools.map(tool => {
                                    return {
                                        name: Fuzzy.prepare(tool),
                                        obj: tool
                                    };
                                }), {
                                    all: true,
                                    key: "name"
                                });
                                root.suggestionList = toolResults.map(tool => {
                                    const toolName = tool.target;
                                    return {
                                        name: `${root.commandPrefix}tool ${toolName}`,
                                        displayName: toolName,
                                        description: Ai.toolDescriptions[toolName]
                                    };
                                });
                            } else if (messageInputField.text.startsWith(root.commandPrefix)) {
                                root.suggestionQuery = messageInputField.text;
                                root.suggestionList = root.allCommands.filter(cmd => cmd.name.startsWith(messageInputField.text.substring(1))).map(cmd => {
                                    return {
                                        name: `${root.commandPrefix}${cmd.name}`,
                                        description: `${cmd.description}`
                                    };
                                });
                            }
                        }

                        function accept() {
                            if (Ai.attachmentEncoding || (!text.trim() && !Ai.pendingFilePath)) return
                            const inputText = text;
                            if (!inputText.startsWith(root.commandPrefix) && !Ai.catalog.ready(Ai.getModel())) {
                                modelPickerPopup.open(Ai.needsSetup)
                                return
                            }
                            if (!Ai.canSwitchChat && /^\/(new|clear|load)(?:\s|$)/.test(inputText)) {
                                Ai.addDivider(Translation.tr("Finish or stop the current reply first"), "schedule", false, "busy")
                                return
                            }
                            clear();
                            _resetHistoryNav();
                            root.handleInput(inputText);
                        }

                        Keys.onPressed: event => {
                            if (event.modifiers === Qt.NoModifier && (event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown)) {
                                messageListView.page(event.key);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Tab && event.modifiers === Qt.NoModifier && suggestions.shown) {
                                suggestions.acceptSelectedWord();
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Up && suggestions.shown) {
                                suggestions.selectedIndex = Math.max(0, suggestions.selectedIndex - 1);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Down && suggestions.shown) {
                                suggestions.selectedIndex = Math.min(Math.max(0, suggestions.count - 1), suggestions.selectedIndex + 1);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Up && event.modifiers === Qt.NoModifier
                                    && messageInputField.cursorRectangle.y <= messageInputField.positionToRectangle(0).y) {
                                // Only when the cursor is already on the first visual line —
                                // otherwise Up on a pasted multi-line draft replaced the whole
                                // box with chat history instead of just moving the cursor up.
                                // Walk back through prior user prompts
                                const hist = messageInputField._userPromptHistory();
                                if (hist.length === 0) { event.accepted = false; return; }
                                if (messageInputField._historyIndex === -1) {
                                    messageInputField._historyDraft = messageInputField.text;
                                }
                                const next = Math.min(hist.length - 1, messageInputField._historyIndex + 1);
                                if (next !== messageInputField._historyIndex) {
                                    messageInputField._historyIndex = next;
                                    messageInputField.text = hist[next];
                                    messageInputField.cursorPosition = messageInputField.text.length;
                                }
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Down && event.modifiers === Qt.NoModifier
                                    && messageInputField.cursorRectangle.y >= messageInputField.positionToRectangle(messageInputField.length).y) {
                                // Same reasoning as Up: a history entry can itself be
                                // multi-line, and Down should move within it until the
                                // cursor is already on its last visual line.
                                // Come forward; at the end, restore the draft
                                if (messageInputField._historyIndex < 0) { event.accepted = false; return; }
                                const hist = messageInputField._userPromptHistory();
                                const next = Math.min(hist.length, messageInputField._historyIndex) - 1;
                                messageInputField._historyIndex = next;
                                if (next < 0) {
                                    messageInputField.text = messageInputField._historyDraft;
                                    messageInputField._historyDraft = "";
                                } else {
                                    messageInputField.text = hist[next];
                                }
                                messageInputField.cursorPosition = messageInputField.text.length;
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Backtab
                                || (event.key === Qt.Key_Tab && (event.modifiers & Qt.ShiftModifier))) {
                                // Shift+Tab cycles the permission mode. Qt reports it
                                // as Key_Backtab on most layouts, but not all.
                                Ai.cyclePermissionMode();
                                event.accepted = true;
                            } else if ((event.key === Qt.Key_Enter || event.key === Qt.Key_Return)) {
                                if (event.modifiers & Qt.ShiftModifier) {
                                    // Insert newline
                                    messageInputField.insert(messageInputField.cursorPosition, "\n");
                                    event.accepted = true;
                                } else if (!messageInputField.text.length && !Ai.pendingFilePath && Ai.pendingCommandMessage()) {
                                    // Your hands are already here. Only on an empty
                                    // box, so Enter never means two things at once.
                                    Ai.approvePendingCommand();
                                    event.accepted = true;
                                } else {
                                    composerBar.submit()
                                    event.accepted = true
                                }
                            } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_V) {
                                // Intercept Ctrl+V to handle image/file pasting
                                if (event.modifiers & Qt.ShiftModifier) {
                                    // Let Shift+Ctrl+V = plain paste at cursor position
                                    messageInputField.insert(messageInputField.cursorPosition, Quickshell.clipboardText);
                                    event.accepted = true;
                                    return;
                                }
                                // Try image paste first
                                const currentClipboardEntry = Cliphist.entries[0] ?? "";
                                const cleanCliphistEntry = StringUtils.cleanCliphistEntry(currentClipboardEntry);
                                if (/^\d+\t\[\[.*binary data.*\d+x\d+.*\]\]$/.test(currentClipboardEntry)) {
                                    // First entry = currently copied entry = image?
                                    decodeImageAndAttachProc.handleEntry(currentClipboardEntry);
                                    event.accepted = true;
                                    return;
                                } else if (cleanCliphistEntry.startsWith("file://")) {
                                    // First entry = currently copied entry = image?
                                    Ai.attachFile(cleanCliphistEntry);
                                    event.accepted = true;
                                    return;
                                }
                                event.accepted = false; // No image, let text pasting proceed
                            } else if (event.key === Qt.Key_Escape) {
                                // Esc precedence: open popup -> abort generation -> detach file
                                if (root.pickerOpen) {
                                    root.closePickers();
                                    event.accepted = true;
                                } else if (suggestions.shown) {
                                    root.suggestionList = []
                                    event.accepted = true
                                } else if (Ai.isGenerating) {
                                    Ai.abortAll();
                                    event.accepted = true;
                                } else if (Ai.pendingFilePath.length > 0) {
                                    Ai.clearAttachment();
                                    event.accepted = true;
                                } else {
                                    event.accepted = false;
                                }
                            } else if ((event.modifiers & Qt.ControlModifier) && (event.modifiers & Qt.ShiftModifier) && event.key === Qt.Key_Period) {
                                // Ctrl+Shift+. to force stop everything
                                Ai.abortAll();
                                event.accepted = true;
                            }
                        }
                    }
                }

                ComposerBar {
                    id: composerBar
                    Layout.fillWidth: true
                    hasText: !!messageInputField.text.trim()
                    modelOpen: modelPickerPopup.isOpen
                    toolsOpen: functionsPopup.isOpen
                    filesOpen: attachmentPicker.isOpen
                    onModelRequested: modelPickerPopup.toggle()
                    onToolsRequested: functionsPopup.toggle()
                    onFilesRequested: attachmentPicker.toggle()
                    onSettingsRequested: root.manageProviders()
                    onSubmitted: {
                        messageInputField.accept()
                        root.focusComposer()
                    }
                }
            }
        }
    }

    // Dragging a file in from a file manager did nothing at all before this —
    // no highlight, no drop target, not even an error. Attaching one was only
    // ever possible via /attach, the file-picker button, or clipboard paste.
    DropArea {
        id: fileDropArea
        anchors.fill: parent
        z: 1000
        enabled: !root.sheetOpen
        property bool draggingFile: false

        onEntered: drag => { fileDropArea.draggingFile = drag.hasUrls; }
        onExited: fileDropArea.draggingFile = false
        onDropped: drop => {
            fileDropArea.draggingFile = false;
            if (drop.urls.length === 0) return;
            if (!drop.urls[0].toString().startsWith("file://")) return
            root.closePickers()
            Ai.attachFile(drop.urls[0].toString())
            root.focusComposer()
            drop.accept();
        }

        Rectangle {
            anchors.fill: parent
            visible: opacity > 0
            opacity: fileDropArea.draggingFile ? 1 : 0
            color: Impulse.base
            border.width: 2
            border.color: Impulse.accent
            radius: Impulse.panelRadius

            Behavior on opacity {
                ImpulseMove { time: 155 }
            }

            ColumnLayout {
                anchors.centerIn: parent
                spacing: Impulse.iconGap
                MaterialSymbol {
                    Layout.alignment: Qt.AlignHCenter
                    iconSize: Appearance.font.pixelSize.hugeass
                    color: Impulse.accent
                    text: "upload_file"
                }
                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    font.pixelSize: Appearance.font.pixelSize.large
                    font.weight: Font.DemiBold
                    color: Impulse.accent
                    text: Translation.tr("Drop to attach")
                }
            }
        }
    }
}
