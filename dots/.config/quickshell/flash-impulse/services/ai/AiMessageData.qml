import QtQuick;

/**
 * Represents a message in an AI conversation. (Kind of) follows the OpenAI API message structure.
 */
QtObject {
    property string role
    property string content
    property string rawContent

    // Reasoning ("thinking") kept out of the content entirely. It used to be spliced
    // into the text as <think> tags, which MarkdownText silently swallows as an
    // unknown tag — so reasoning rendered as part of the answer with no way to tell
    // them apart. Strategies now append here instead, separating discrete blocks
    // with a blank line so the UI can show them as steps.
    property string reasoning
    property double reasoningStartTime: 0 // ms, first reasoning chunk
    property double reasoningEndTime: 0   // ms, first content chunk after reasoning
    property int reasoningTokens: 0       // reported by the API where available
    readonly property bool hasReasoning: reasoning.length > 0
    readonly property real reasoningSeconds: (reasoningStartTime > 0 && reasoningEndTime > reasoningStartTime)
        ? (reasoningEndTime - reasoningStartTime) / 1000 : 0
    // True while reasoning is still arriving — drives the header ticker.
    readonly property bool reasoningActive: reasoningStartTime > 0 && reasoningEndTime === 0 && !done
    // Wall-clock creation time, shown on hover. Zero on messages saved before this
    // existed, which the UI treats as "no timestamp" rather than 1970.
    property double timestamp: Date.now()
    property string fileMimeType
    property string fileUri
    property string fileBase64
    property string fileTextContent  // Extracted text content from non-image files
    property string localFilePath
    property string model
    property bool done: false
    property var annotations: []
    property var annotationSources: []
    property list<string> searchQueries: []
    // The subset of searchQueries whose helper process is still running. Without
    // this a search chip appeared the instant the tool was called and looked
    // identical whether the search was in flight, finished, or had failed — so a
    // multi-second lookup read as a flicker and then a stall.
    property list<string> pendingToolQueries: []
    property string functionName
    property var functionCall
    property var functionCalls: []
    property string toolCallId: ""
    property bool toolDetail: false
    property var completedPeers: []
    property string responseGroup: ""
    property string functionResponse
    property bool functionPending: false
    // Not serialized. Only the user can grant another read of this exact version.
    property var readOffer: null
    property var settingUndo: null
    property var functionCallParts
    // Gemini 3's "thought signature", carried on whichever part of a streamed
    // turn the model attaches it to — which in practice is often an earlier
    // thought chunk, not the chunk that finally carries the functionCall. Held
    // here across chunks so it can be grafted onto the functionCall part before
    // it's saved to functionCallParts; see GeminiApiStrategy._processJsonObject.
    property string pendingThoughtSignature: ""
    property bool visibleToUser: true

    // Earlier answers to the same question, kept when you regenerate instead of
    // being overwritten. Each entry is a plain snapshot — content, reasoning,
    // which model wrote it — so switching between them is a field swap and needs
    // nothing from the network.
    property var variants: []
    property int variantIndex: 0
    readonly property int variantCount: (variants?.length ?? 0) + 1
    readonly property bool hasVariants: variantCount > 1

    // Set on a message that marks an event rather than something anyone said —
    // the model was switched, the context was compacted. The UI draws it as a
    // labelled hairline in place of the usual author/body/controls.
    property string dividerText
    property string dividerIcon
    // Groups dividers that supersede one another, so cycling a setting
    // replaces its line instead of adding one per step.
    property string dividerKey

    // Shell-command lifecycle, for the command block.
    //
    // This used to be spliced into `content` as a ```command fence and read back
    // out by sniffing the rendered text: "did the body contain a ✓". So a command
    // whose own output contained a check mark reported success, one awaiting
    // approval looked identical to one already running, and every line of stdout
    // re-parsed the entire message's markdown. State belongs here.
    property string commandState: "" // "" | "pending" | "running" | "done" | "failed" | "rejected"
    property string commandText      // exactly what will run, so the user approves what they read
    property string commandOutput    // tail of the output, shown in the block
    property int commandExitCode: 0
    property string commandVerdict   // why the safety pipeline allowed it or asked for review
    property bool commandAutoApproved: false
    // What the step is called, and whether its text is a shell command. A file
    // write is not a `$` line, and labelling it "Write /path" the way Claude
    // Code does is what makes the two look like the same product.
    property string commandTitle
    property bool commandShowPrompt: true
    // Transient. Only the exact reviewed request is eligible for execution.
    property var commandArgs: null
    property bool commandExternal: false

    // Claude Code runs many tools in one turn under its own permission system,
    // so the single command above can't describe it. Each entry is
    // { id, tool, text, output, state } and renders as the same block a command
    // from any other model does — the point being that a Claude Code turn should
    // not look like a different program.
    property var toolCalls: []

    // A multiple-choice question the model asked instead of guessing. Same
    // "pending until the user acts" idea as a command, but there's nothing to
    // approve or reject — just an option to pick.
    // One to four of them, each { question, header, multiSelect, options:[{label,
    // description}] } — the shape Claude Code's AskUserQuestion uses, so a
    // question from the CLI and a question from any other model are the same
    // object and draw as the same block.
    property var askQuestions: []
    property bool askPending: false
    // Question index -> array of chosen labels. An array even for single-select,
    // so the block and the answer-formatting don't need two code paths.
    property var askAnswers: ({})
    // Claude Code can't be answered through its own tool call from here, so its
    // questions are answered by sending the choice as the next message instead.
    property bool askByReply: false

    // Superseded by askQuestions; still read when loading older chats.
    property string askQuestion
    property var askOptions: []
    property string askAnswer
}
