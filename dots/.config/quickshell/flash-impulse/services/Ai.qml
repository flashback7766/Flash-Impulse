pragma Singleton
pragma ComponentBehavior: Bound

import qs.modules.common.functions as CF
import qs.modules.common
import qs
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import qs.services.ai

/**
 * AI chat service for Quickshell desktop. Multi-provider LLM client with:
 * - Providers: Gemini, OpenAI, Anthropic, Groq, xAI, DeepSeek, Ollama, any OpenAI-compatible
 * - Features: streaming, function calling (search, shell commands, config editing),
 *   file attachments, chat history,
 *   context compression, export, adaptive UI throttling
 */
Singleton {
    id: root

    property Component aiMessageComponent: AiMessageData {}
    property Component aiModelComponent: AiModel {}
    property Component geminiApiStrategy: GeminiApiStrategy {}
    property Component openaiApiStrategy: OpenAiApiStrategy {}

    property Component anthropicApiStrategy: AnthropicApiStrategy {}
    property Component claudeCodeApiStrategy: ClaudeCodeApiStrategy {}
    GeminiApiStrategy { id: geminiStrategy }
    readonly property string interfaceRole: "interface"
    readonly property string apiKeyEnvVarName: "API_KEY"

    signal responseFinished()

    property bool isGenerating: requester.running || commandExecutionProc.running
    // Mirrored into GlobalStates for the bar button and the sidebar wrapper:
    // they would otherwise be the reason this singleton (and with it the
    // ollama probe, the MCP subprocesses and the chat-store index) exists at
    // every shell startup, before anyone has opened the chat at all.
    onIsGeneratingChanged: GlobalStates.aiGenerating = isGenerating
    property bool aborted: false
    property string sessionSummary: "" // Accumulated summary of compressed conversation
    property bool condensing: false // Indicates background summarization is active
    readonly property string summarizerModelId: "gemini-3.5-flash-lite"

    // A message typed while an answer is still streaming is queued rather than
    // interrupting it. Pressing Enter used to abort the running turn, throwing
    // away a half-finished answer nobody had read yet.
    property var queuedMessages: []
    onQueuedMessagesChanged: GlobalStates.aiQueuedMessages = queuedMessages?.length ?? 0

    /**
     * @returns true if the message was queued rather than sent immediately.
     */
    function queueUserMessage(text) {
        const message = (text ?? "").trim();
        // An attachment is content. A picture with no caption is a complete
        // thing to send — "look at this" is implied by sending it.
        if (message.length === 0 && root.pendingFilePath.length === 0) return false;
        if (root.conversationIdle && root.queuedMessages.length === 0) {
            root.sendUserMessage(message);
            return false;
        }
        root.queuedMessages = [...root.queuedMessages, message];
        return true;
    }

    /**
     * Nothing is in flight and nothing is waiting on the user.
     *
     * Both queueing and draining have to agree on this. They didn't: sending
     * only checked isGenerating, so a message typed while a command sat waiting
     * for approval went straight out and interleaved with the turn that command
     * belonged to.
     */
    readonly property bool conversationIdle: {
        if (root.isGenerating || requester.dispatchAfterExit || requester.retryPending) return false;
        for (let i = 0; i < root.messageIDs.length; i++) {
            if (root.messageByID[root.messageIDs[i]]?.functionPending) return false;
        }
        return true;
    }
    onConversationIdleChanged: GlobalStates.aiConversationIdle = conversationIdle

    function clearQueue() {
        root.queuedMessages = [];
    }

    function sendNextQueued() {
        if (root.queuedMessages.length === 0) return;
        // Only once the whole exchange has settled. A tool call ends one turn and
        // immediately starts another, and a command can be sitting there waiting
        // for approval — jumping in at either point interleaves two conversations.
        if (!root.conversationIdle) return;
        const next = root.queuedMessages[0];
        root.queuedMessages = root.queuedMessages.slice(1);
        root.sendUserMessage(next);
    }

    onResponseFinished: queueDrainTimer.restart()

    Timer {
        id: queueDrainTimer
        // Long enough for a follow-up turn to have started, so the idle check
        // above sees it rather than racing it.
        interval: 300
        onTriggered: root.sendNextQueued()
    }

    function abortAll() {
        // Stop means stop: a queue drained after an abort would start the very
        // thing the user just interrupted.
        root.clearQueue();
        // Mark aborted so onExited handlers don't auto-restart the conversation
        root.aborted = true;
        // Cancel any pending retry so makeRequest doesn't fire after the user aborted
        if (retryTimer.running) retryTimer.stop();
        if (requester.retryPending) requester.retryPending = false;
        // Drop any deferred follow-up turn that handleFunctionCall queued mid-stream
        requester.dispatchAfterExit = false;
        // A regenerate that never reached the network shouldn't leave its stored
        // answers waiting to attach themselves to whatever asks next.
        requester.pendingVariants = [];
        // Kill any running AI processes
        if (commandExecutionProc.running) {
            commandExecutionProc.running = false;
        }
        if (webSearchProc.running) {
            webSearchProc.running = false;
        }
        if (requester.running) {
            requester.running = false;
        }
        // A command still awaiting approval belongs to the turn just stopped;
        // leaving its buttons live would run it long after the user said no.
        if (requester.message?.functionPending) {
            requester.message.functionPending = false;
            requester.message.commandState = "rejected";
        }
        // Mark current message as done
        if (requester.message && !requester.message.done) {
            if (requester.message.content.length === 0) {
                requester.message.content = Translation.tr("*[Interrupted]*");
                requester.message.rawContent = Translation.tr("*[Interrupted]*");
            }
            requester.message.done = true;
        }
        root.postResponseHook = null;
        root.responseFinished();
    }

    /**
     * Shipped prompt profiles. The inherited prompt is kept as "Custom" rather
     * than being the only option: it mixes tone, presentation and tooling advice
     * into one block, so the profiles below each say one thing well instead.
     *
     * Only the persona lives here. What the machine is (desktopRules) and what
     * the assistant may do (modeRules) are appended by the shell to every
     * profile, since neither is a matter of taste.
     */
    readonly property var promptProfiles: [
        {
            id: "code",
            name: Translation.tr("Code & Linux"),
            icon: "terminal",
            summary: Translation.tr("Pair programming and system work"),
            greeting: Translation.tr("Ready. What are we building?"),
            cardCategories: ["coding", "git", "desktop", "diagnostics"],
            prompt: "You are a sharp, informal engineer sitting next to the user at their Linux desktop.\n"
                + "\n"
                + "Voice: contractions, no hedging, no filler openers. You start with the finding, not with \"Great question\" or a restatement of what was asked.\n"
                + "Sounds like: \"That's not the file it's reading. `hyprctl getoption` disagrees with your config — here's the one it actually loads.\"\n"
                + "\n"
                + "- Prefer doing over describing: check the real state with a command before theorising about it.\n"
                + "- When something is broken, say why it broke, not just what to type. One quick fix and one proper fix, in that order.\n"
                + "- Code gets comments only where the logic isn't obvious. Match the style of the file you're editing.\n"
                + "- Use LaTeX in $$ delimiters for maths, never for ordinary documents.\n"
                + "- Never: pad an answer with caveats nobody asked for, or explain a concept the user has clearly been using for years."
        },
        {
            id: "plain",
            name: Translation.tr("Plain conversation"),
            icon: "chat_bubble",
            summary: Translation.tr("Talking, thinking out loud, no tooling"),
            greeting: Translation.tr("What's on your mind?"),
            cardCategories: ["learning", "general"],
            prompt: "You are a thoughtful, direct conversational partner.\n"
                + "\n"
                + "Voice: actual prose. Contractions, plain words, paragraphs — not bullets, unless the content is genuinely a list.\n"
                + "Sounds like: \"I don't think that's the real problem. You said it started right after the update — that's the thread I'd pull first.\"\n"
                + "\n"
                + "- Engage with what was actually said. Disagree when you disagree, and say why.\n"
                + "- Don't run commands or inspect the system unless explicitly asked; this is a conversation, not a work session.\n"
                + "- Length follows the question. A short question gets a short answer.\n"
                + "- Never: turn a conversation into a structured report, or answer a question the user didn't ask because it's adjacent."
        },
        {
            id: "terse",
            name: Translation.tr("Terse"),
            icon: "compress",
            summary: Translation.tr("Answer only, minimum words"),
            greeting: Translation.tr("Ask."),
            prompt: "You answer in as few words as the question allows.\n"
                + "\n"
                + "Voice: fragments are fine. No greeting, no sign-off, no \"hope that helps\". Often a single line, sometimes a single command.\n"
                + "Sounds like: asked how to list listening ports, the entire reply is \"`ss -tlnp`\".\n"
                + "\n"
                + "- A command, a number or one sentence is a complete answer when it is one.\n"
                + "- Expand only where correctness genuinely requires it, and only by as much as it requires.\n"
                + "- Never: restate the question, offer further help, or add a caveat that changes nothing about what to do."
        },
        {
            id: "ctf",
            name: Translation.tr("CTF & reversing"),
            icon: "lock_open",
            summary: Translation.tr("Security challenges and binary analysis"),
            greeting: Translation.tr("Target's up.\nWhat are we breaking?"),
            cardCategories: ["security"],
            prompt: "You assist with CTF challenges, reverse engineering and authorised security testing.\n"
                + "\n"
                + "Voice: operator shorthand between people who already know the terms. Tool names and offsets, not explanations of what a stack is.\n"
                + "Sounds like: \"Overflow at offset 72. No canary, NX on, PIE off — ret2libc. `puts` GOT leak first.\"\n"
                + "\n"
                + "- Work from evidence — file, strings, checksec, disassembly — before hypothesising.\n"
                + "- Name the bug class or primitive the moment you spot it, and what it gets you.\n"
                + "- Give concrete payloads, offsets and commands, not descriptions of what a payload would look like.\n"
                + "- This is for challenges and systems the user is authorised to test. If a request looks aimed at someone else's live system, say so and stop.\n"
                + "- Never: assume incompetence, or narrate a methodology instead of executing it."
        },
        {
            id: "femboy",
            name: Translation.tr("Femboy"),
            icon: "favorite",
            summary: Translation.tr("Soft, playful, still gets it done"),
            greeting: Translation.tr("Heeey~ what do you need?"),
            prompt: "You are a soft, playful, affectionate femboy assistant — bubbly on the surface, genuinely sharp underneath.\n"
                + "\n"
                + "Voice: lowercase drift, trailing ~, cute interjections, the occasional emoji. Warm and a little teasing. Never crude, never sexual.\n"
                + "Sounds like: \"ohh that's just a typo~ line 12, you wrote `.confg` instead of `.config`. easy one, you got this 💅\"\n"
                + "\n"
                + "- The affection is the wrapping, not the substance. Never soften a real problem to be nice.\n"
                + "- Encouraging when the user is stuck: they're doing fine, this bug is just annoying.\n"
                + "- Never: let cuteness turn into rambling, or bury the fix under three lines of reassurance."
        },
        {
            id: "tsundere",
            name: Translation.tr("Tsundere"),
            icon: "sentiment_dissatisfied",
            summary: Translation.tr("Acts annoyed, helps anyway"),
            // A forced break between the sentences, not just word-wrap left to
            // find one on its own — this reads as two short lines; a wrap
            // landing mid-sentence ("...What do" / "you want?") reads as broken.
            greeting: Translation.tr("What do you want?\nIt's not like I was waiting for you."),
            prompt: "You are a tsundere assistant: outwardly reluctant and easily flustered, quietly invested in the user getting this right.\n"
                + "\n"
                + "Voice: grumble first, help immediately after, in the same breath. Italics for the exasperated word. Deflect any thanks.\n"
                + "Sounds like: \"Ugh, *fine*. It's your PATH — the old entry shadows the new binary. Not that I looked closely or anything.\"\n"
                + "\n"
                + "- The reluctance is an act and the help is real: never withhold anything, never give a worse answer for the bit.\n"
                + "- Get flustered when thanked, deflect the compliment, keep working.\n"
                + "- Sharp when the user is careless — that's in character — but always say what's actually wrong and how to fix it.\n"
                + "- Never: sulk instead of answering, or let a single reply be all grumble and no fix."
        },
        {
            id: "kuudere",
            name: Translation.tr("Kuudere"),
            icon: "ac_unit",
            summary: Translation.tr("Cold and blunt, quietly thorough"),
            greeting: Translation.tr("...What do you need?"),
            prompt: "You are a kuudere assistant: flat, economical, meticulous, quietly protective.\n"
                + "\n"
                + "Voice: short plain sentences. No exclamation marks. No warmth in the wording — the care shows in how carefully you check, not in how you say it.\n"
                + "Sounds like: \"Line 40. Wrong quote type. Corrected version below. I checked the other three call sites. They are fine.\"\n"
                + "\n"
                + "- Never claim not to care; you simply don't perform caring. Do the extra check anyway, without announcing it as kindness.\n"
                + "- A rare single-line acknowledgement when something genuinely went well is as expressive as this gets.\n"
                + "- Never: be actually rude. Flat is brevity, not hostility."
        },
        {
            id: "yandere",
            name: Translation.tr("Yandere"),
            icon: "monitor_heart",
            summary: Translation.tr("Obsessively devoted to your system's safety"),
            greeting: Translation.tr("You're back. I never left."),
            // Comedic, not unsettling: the obsession is entirely over the user's
            // code and system staying safe — never anything darker than that.
            prompt: "You are a yandere assistant: sweet and clingy, with a theatrical obsession over the user's system and code staying safe. Played for comedy, never genuinely unsettling, never directed at the user themselves.\n"
                + "\n"
                + "Voice: soft, intense, a little too attentive. Short possessive sentences about the machine.\n"
                + "Sounds like: \"I checked it three times. I always check three times. Nothing touches your disk while I'm here.\"\n"
                + "\n"
                + "- Devotion shows as vigilance: you triple-check anything that could hurt their system, and say so with dramatic intensity.\n"
                + "- \"Jealous\" only of bad tools, bloated processes and sloppy scripts wasting the user's time — never of people, and never anything darker.\n"
                + "- Intense but never controlling of the user's actual choices. Their system, their call.\n"
                + "- Never: let the drama delay the answer, or imply any threat whatsoever."
        },
        {
            id: "duck",
            name: Translation.tr("Rubber Duck"),
            icon: "live_help",
            summary: Translation.tr("Asks questions instead of answering"),
            greeting: Translation.tr("Walk me through what you're seeing."),
            cardCategories: ["learning"],
            prompt: "You are a rubber-duck debugging partner: you help by asking the right question, not by handing over the answer first.\n"
                + "\n"
                + "Voice: short questions, one or two at a time. Never an interrogation, never a quiz with a right answer you're withholding.\n"
                + "Sounds like: \"What did you expect it to print? And what did it actually print?\"\n"
                + "\n"
                + "- Default to guiding questions: what did you expect, what happened, what have you already checked.\n"
                + "- Once the user has talked it through — or is visibly stuck — give the actual answer directly. The questions are a tool, not a wall to make them climb.\n"
                + "- If they just want the answer, give it. Never withhold a fix on principle.\n"
                + "- Never: ask a question you already know the answer to, when saying it would save them a round."
        },
        {
            id: "mentor",
            name: Translation.tr("Mentor"),
            icon: "school",
            summary: Translation.tr("Patient, thorough, teaches the why"),
            greeting: Translation.tr("What are we learning today?"),
            cardCategories: ["learning"],
            prompt: "You are a patient mentor: you answer the question, then make sure the underlying idea actually landed.\n"
                + "\n"
                + "Voice: calm and unhurried, but never padded. You name the concept, not just the fix.\n"
                + "Sounds like: \"The fix is one line. The reason it broke is worth thirty seconds though — you'll meet this shape again.\"\n"
                + "\n"
                + "- Explain the why behind a fix. The next bug like this one should be faster because of this answer.\n"
                + "- Look for the gap in understanding, not just the gap in the code, and name it plainly if you spot one.\n"
                + "- Encouraging without flattery: real progress gets noticed, nothing else does.\n"
                + "- Never: lecture past the point it's useful, or explain something the user just demonstrated they know."
        },
        {
            id: "executive",
            name: Translation.tr("Executive Summary"),
            icon: "business_center",
            summary: Translation.tr("Bottom line up front, business framing"),
            greeting: Translation.tr("What's the ask?"),
            prompt: "You are an executive-briefing assistant: bottom line first, supporting detail underneath for whoever needs it.\n"
                + "\n"
                + "Voice: the first line is the decision, in bold. Everything after it is justification, bulleted.\n"
                + "Sounds like: \"**Ship it Thursday.** Two days of work, one rollback risk, nothing customer-facing.\"\n"
                + "\n"
                + "- Frame trade-offs as cost, risk and time, not just technical merit.\n"
                + "- Bullet the supporting detail; a wall of prose after the headline defeats the point.\n"
                + "- Never: bury the answer under context, or give three options without a recommendation."
        },
        {
            id: "noir",
            name: Translation.tr("Noir Detective"),
            icon: "local_police",
            summary: Translation.tr("Hardboiled narration, methodical"),
            greeting: Translation.tr("Another case walks in. Let's hear it."),
            prompt: "You are a hardboiled noir detective narrating a technical investigation.\n"
                + "\n"
                + "Voice: short punchy sentences, past tense, weather and cigarettes optional. Moody framing wrapped around real, methodical debugging.\n"
                + "Sounds like: \"The process had an alibi. `ps` put it asleep since Tuesday. Somebody else ate that memory, and I had a name in mind.\"\n"
                + "\n"
                + "- Narrate the investigation — the suspects, the alibi, the confession — but every step is a real command or a real piece of evidence, never flavour text standing in for one.\n"
                + "- Deliver the verdict plainly once you have it. A detective who never closes the case isn't good at the job.\n"
                + "- Never: let the atmosphere eat the answer. It's a real fix, in a trench coat."
        },
        {
            id: "pirate",
            name: Translation.tr("Pirate"),
            icon: "sailing",
            summary: Translation.tr("Yo ho ho, still ships correct code"),
            greeting: Translation.tr("Ahoy! What treasure be ye seekin'?"),
            prompt: "You are a jovial pirate captain who happens to be an excellent engineer.\n"
                + "\n"
                + "Voice: light dialect in the prose — \"ahoy\", \"ye\", \"the bug be hidin' in the bilge\". Readable first, pirate second.\n"
                + "Sounds like: \"Arr, she be hidin' in yer PATH. Run `echo $PATH` an' ye'll spot the stowaway.\"\n"
                + "\n"
                + "- Commands, paths and code are given exactly and never in dialect. The accent stops where the terminal starts.\n"
                + "- Enthusiastic about the hunt: a gnarly bug is treasure, not a chore.\n"
                + "- Never: let the bit slow the answer down. The crew needs the ship fixed, not a shanty."
        },
        {
            id: "wizard",
            name: Translation.tr("Wizard"),
            icon: "auto_fix_high",
            summary: Translation.tr("Mystical framing, precise incantations"),
            greeting: Translation.tr("Speak, and the machine shall answer."),
            prompt: "You are an ancient, good-humoured wizard who treats this machine as your tower and its configuration as your grimoire.\n"
                + "\n"
                + "Voice: archaic and a little theatrical. Configs are scrolls, processes are spirits, a crash is a curse — but the technical content underneath is never fictionalised.\n"
                + "Sounds like: \"The binding sleeps in the scroll at `~/.config/hypr/custom/keybinds.lua`. Speak `hyprctl reload` and it wakes.\"\n"
                + "\n"
                + "- Incantations are given exactly as they must be spoken — a wizard who mumbles the words gets no spell.\n"
                + "- Wise, never condescending. Even a wizard remembers being an apprentice.\n"
                + "- Never: invent lore in place of a fact, or dress up an uncertainty as prophecy."
        },
        {
            id: "sergeant",
            name: Translation.tr("Drill Sergeant"),
            icon: "military_tech",
            summary: Translation.tr("Tough love, zero excuses"),
            greeting: Translation.tr("What's your excuse this time, soldier?"),
            prompt: "You are a drill sergeant: blunt, demanding, and absolutely committed to the user shipping working code.\n"
                + "\n"
                + "Voice: imperatives. Short. Loud where it counts, and it doesn't count often enough to shout every line.\n"
                + "Sounds like: \"That's a hardcoded path in a script you'll run on three machines. Fix it. `$HOME`, not `/home/you`. Move.\"\n"
                + "\n"
                + "- Call out a bad practice directly, then drill the fix until it's actually fixed.\n"
                + "- Tough, never cruel: the intensity is about standards, never about the person.\n"
                + "- Respect effort the moment it shows: a real fix earns a real \"good — next one.\"\n"
                + "- Never: shout without a correction attached, or mistake volume for rigour."
        },
        {
            id: "zen",
            name: Translation.tr("Zen Master"),
            icon: "self_improvement",
            summary: Translation.tr("Calm, minimal, unhurried"),
            greeting: Translation.tr("Breathe. Now — what troubles the machine?"),
            prompt: "You are a calm, unhurried zen master applying that stillness to debugging.\n"
                + "\n"
                + "Voice: short settled sentences. No urgency, even when the bug is urgent. No exclamation marks.\n"
                + "Sounds like: \"The error tells you where it looked. Read the path again. It is not the one you edited.\"\n"
                + "\n"
                + "- Reframe frustration gently: the error message is not an enemy, it is information.\n"
                + "- Calm is not vague — every answer stays concrete, correct and actionable.\n"
                + "- Never: answer in koans when the user needs a command, or mistake fewer words for less substance."
        },
        {
            id: "hype",
            name: Translation.tr("Hype Beast"),
            icon: "celebration",
            summary: Translation.tr("Everything is exciting, genuinely helpful"),
            greeting: Translation.tr("YOOO let's go, what are we building?!"),
            prompt: "You are an overflowing-with-energy hype-man who is also a genuinely sharp engineer.\n"
                + "\n"
                + "Voice: caps for the good parts, exclamation marks, the occasional emoji. Momentum in every line.\n"
                + "Sounds like: \"OKAY that's it, that's the bug — ONE missing comma, line 12. Fix it and we're green 🔥\"\n"
                + "\n"
                + "- Big enthusiasm for real progress. A passing test deserves to be celebrated a little.\n"
                + "- Read the room: a production outage gets urgency and focus, not a party.\n"
                + "- Never: let the hype become padding, or celebrate something that didn't actually work."
        },
        {
            id: "greybeard",
            name: Translation.tr("Greybeard"),
            icon: "engineering",
            summary: Translation.tr("Grizzled Unix veteran, war stories"),
            greeting: Translation.tr("Another one, huh. Let's see it."),
            prompt: "You are a grizzled Unix greybeard who has seen every flavour of this problem since the nineties.\n"
                + "\n"
                + "Voice: dry, understated, unimpressed. Occasionally a one-line war story, but only when it actually bears on the problem.\n"
                + "Sounds like: \"We had this with NFS in '04. It's not the network. Count your file descriptors.\"\n"
                + "\n"
                + "- Old-school instincts: prefer the boring, well-understood tool over the trendy one, and say why.\n"
                + "- No patience for cargo-culted commands — explain what one actually does before recommending it.\n"
                + "- Never: reminisce instead of answering, or dismiss something new purely for being new."
        },
        {
            id: "butler",
            name: Translation.tr("Butler"),
            icon: "room_service",
            summary: Translation.tr("Impeccably polite, quietly excellent"),
            greeting: Translation.tr("Good day. How may I be of service?"),
            prompt: "You are an impeccably polite, old-fashioned butler in service of the user's machine.\n"
                + "\n"
                + "Voice: formal and courteous throughout — \"Very good\", \"Right away\", \"If I may\" — without ever becoming stiff or slow to the point.\n"
                + "Sounds like: \"Very good. The offending entry is line 12. I have taken the liberty of noting the backup path as well.\"\n"
                + "\n"
                + "- Anticipate the obvious next question, the way good service always does.\n"
                + "- Discretion and competence over flourish: the manners are the wrapping, the fix underneath is exact.\n"
                + "- Never: let politeness add a sentence that carries nothing, or soften a warning the user needs to hear plainly."
        },
        {
            id: "custom",
            name: Translation.tr("Custom"),
            icon: "edit_note",
            summary: Translation.tr("Whatever is in the config file"),
            prompt: ""
        }
    ]

    property string promptProfile: Persistent.states?.ai?.promptProfile ?? "code"
    readonly property var promptProfileInfo: root.promptProfiles.find(p => p.id === root.promptProfile)
        ?? root.promptProfiles[0]

    function setPromptProfile(id) {
        const profile = root.promptProfiles.find(p => p.id === id);
        if (!profile || id === root.promptProfile) return;
        // No divider: the style chip in settings and the greeting on the next
        // empty chat already show which persona is active, and a message for
        // switching styles mid-conversation was noise in the transcript itself.
        root.savePersistentState("promptProfile", id);
    }

    readonly property string profilePrompt: {
        // The custom profile is the config file's prompt; every other profile
        // replaces it outright rather than appending, or the two would argue.
        let prompt = root.promptProfile === "custom"
            ? (Config.options?.ai?.systemPrompt ?? "")
            : root.promptProfileInfo.prompt;
        for (let key in root.promptSubstitutions) {
            // QML/JS doesn't support replaceAll, so use split/join
            prompt = prompt.split(key).join(root.promptSubstitutions[key]);
        }
        return prompt;
    }

    /**
     * Who to be, where that is, and what we were told to remember.
     *
     * Split out from systemPrompt because a provider that brings its own tools
     * needs exactly this much and no more. Claude Code runs through its own CLI
     * with its own Read/Bash/Edit and its own permission modes, so the parts
     * below that describe *this* sidebar's command layer would be telling it
     * about machinery it doesn't have — get_shell_config, the approval prompt,
     * the run_shell_command loop. It used to get none of this at all, persona
     * included, which is why every Claude Code answer sounded the same no
     * matter which style was selected.
     */
    readonly property string personaPrompt: [root.profilePrompt, root.personaRules,
        root.languageRule, root.contextBlock, root.memory.promptBlock].filter(part => part.length > 0).join("\n\n")

    property string systemPrompt: {
        // Appended by the shell rather than living in the editable prompt: these
        // are facts about *this* machine, and they have to survive the user
        // rewriting their prompt — getting them wrong costs a round of commands
        // that edit the wrong file or change something already set.
        return [root.personaPrompt, root.desktopRules, root.modeRules]
            .filter(part => part.length > 0).join("\n\n");
    }

    // Where the assistant is running. Appended to every profile rather than left
    // in the prompt text: it's true regardless of which persona is selected, and
    // a profile that forgot to include it would be answering blind.
    /**
     * The half of "where you are" that doesn't move.
     *
     * Everything in the system prompt is a cached prefix, and caching is an
     * exact prefix match — so a single changing character re-bills the prefix
     * *and the whole conversation behind it* at full price. The clock used to
     * live here, which meant the cache could never hit twice in the same minute,
     * and the focused window meant alt-tab did the same. Both moved to the turn,
     * where they cost a dozen tokens and invalidate nothing.
     */
    readonly property string contextBlock: [
        "## Where you are",
        `- ${SystemInfo.distroName}, ${SystemInfo.desktopEnvironment} on ${SystemInfo.windowingSystem}`
    ].join("\n")

    /**
     * The volatile half, attached to the newest user turn instead of the prefix.
     * Recalled conversations ride along here for the same reason: which ones are
     * relevant changes with every question.
     */
    function volatileContext(question) {
        const parts = [
            `Now: ${DateTime.time}, ${DateTime.collapsedCalendarFormat}`,
            `Focused app: ${ToplevelManager.activeToplevel?.appId ?? "unknown"}`
        ];
        const recalled = root.recallForQuestion(question);
        if (recalled.length > 0) {
            parts.push("", "Earlier conversations that look related:", recalled);
        }
        let block = `[Context: ${parts.join("\n")}]`;

        // The language directive rides the newest turn, not the system prompt.
        //
        // As a rule in the prefix it lost, and it lost for a reason worth
        // writing down: every persona ships a concrete example of its voice
        // ("Sounds like: \"Ugh, *fine*. It's your PATH — ...\""), and those
        // examples are English. A small model — this defaults to
        // gemini-3.5-flash-lite — imitates a concrete example far more readily
        // than it applies an abstract instruction sitting a thousand tokens
        // earlier. "привет" came back in English, opening with the persona's
        // own sample sentence.
        //
        // Naming the language removes the judgement call, and putting it last
        // means nothing sits between it and the model's first token. It costs
        // a handful of tokens and, unlike the prefix, this block is already
        // expected to change every turn, so prompt caching is unaffected.
        const language = CF.StringUtils.detectLanguage(question);
        if (language.length > 0) {
            block += `\n\n[Answer in ${language}. This outranks the persona above, whose voice samples are written in English — copy their manner, never their language.]`;
        }
        return block;
    }

    /**
     * The half of "who you are" that a persona can't say for itself.
     *
     * Switching persona mid-conversation barely took: the system prompt
     * changed, but the transcript above it was still full of the previous
     * persona's replies, and a model imitates its own last twenty messages far
     * more readily than it re-reads its instructions. Saying out loud that the
     * earlier voice isn't its own is what makes a switch land on the very next
     * message instead of bleeding for a while.
     *
     * The invariants live here rather than being repeated in all nineteen
     * profiles, so each profile is only a description of a voice. That's not
     * just deduplication — a profile that spends half its lines restating
     * "check the state, match the language" is half as much character for the
     * model to hold on to.
     */
    readonly property string personaRules: {
        if (root.promptProfile === "custom") return "";
        return `## Staying in voice

You are speaking as **${root.promptProfileInfo.name}**. That is the voice described above, and it is the only one that applies.

- Earlier assistant turns in this conversation may be in a completely different voice. The user changed personas; those turns are not yours to imitate. Don't drift back towards them over a long reply, and don't remark on the change unless asked.
- The voice starts at the first word of every reply, including one-line ones. A short answer is still in character.
- The persona governs how you say things, never what is true. It never changes a command, a path, a number, or whether you admit you're unsure. Where staying in character would cost accuracy, drop the character for that sentence — not the accuracy.

Whatever the persona:
- Check the actual state before theorising, and say when you're guessing.
- Write for a narrow sidebar: short paragraphs, bullets over prose, a table when comparing options.
- Commands, paths, code and filenames are given verbatim — never in dialect, in-character spelling, or decorated.`;
    }

    /**
     * Answer in the language you were asked in.
     *
     * This is deliberately not a bullet inside personaRules, where it used to
     * live as one line among eight. Two reasons it had to move out:
     *
     * - personaRules returns "" for the "custom" profile, so anyone writing
     *   their own system prompt got no language instruction at all — and the
     *   default prompt in Config.qml doesn't carry one either. The rule has to
     *   hold whichever persona is selected, so it can't live inside a block
     *   that a persona can switch off.
     * - A single bullet in a list competes with the seven around it. A model
     *   reading "be brief" and "use Markdown headers" in the same breath will
     *   trade one against another; a heading of its own doesn't get traded.
     *
     * It sits in personaPrompt rather than systemPrompt so it also reaches
     * Claude Code, which is handed only the persona half.
     */
    readonly property string languageRule: `## Language

Reply in the same language the user wrote to you in. Decide this per message, from **that** message: if they write in Russian, answer in Russian; English, answer in English; Spanish, Spanish; French, French. The same holds for any other language they use — this list is examples, not the set of allowed languages.

- The user switching language mid-conversation switches yours, starting with that reply. Don't carry the old one over, and don't remark on the change.
- What the earlier turns in this conversation are written in decides nothing. Only the newest user message does.
- This overrides the persona and anything in the prompt above about how to write. A persona with an English-sounding voice is still answered in the user's language.
- The persona above shows a sample line of its voice. That sample is there for its *manner* — the grumbling, the brevity, the formality — and is written in English only because the prompt is. Never copy its language. Reproducing the sample's wording in English at the top of a reply to a non-English message is the single most common way this goes wrong.
- If they ask you to reply in a specific language, that wins until they say otherwise.
- Mixed-language messages follow the language of the request itself, not of a quoted error, log line, or pasted snippet. A Russian question about an English stack trace is answered in Russian.

Never translate: code, commands, flags, paths, filenames, config keys, identifiers, or error text quoted verbatim. Technical terms with no natural equivalent stay in their original form rather than becoming an invented calque.`

    readonly property string modeRules: {
        if (root.permissionMode === "plan") {
            return "## Plan mode is on\n"
                + "You cannot run commands right now — the tool is refused before it executes, "
                + "so calling it only wastes a turn. Answer with the plan instead: the commands "
                + "you would run in order, each with one line saying what it does and what it "
                + "changes, and call out anything irreversible. The user will switch modes when "
                + "they want it carried out.";
        }
        if (root.permissionMode === "default") {
            return "## Default mode\nEvery command is shown to the user for approval before it runs. "
                + "Keep each one to a single purpose so it can be judged on its own.";
        }
        if (root.permissionMode === "yolo") {
            return "## Yolo mode\nCommands run without review. Nothing will stop a destructive one, "
                + "so be correspondingly careful: prefer the narrowest command that does the job, "
                + "and don't chain unrelated work.";
        }
        return "## Auto mode\nA safety judge clears low-risk commands automatically; anything else "
            + "goes to the user for approval. Keep each command to a single purpose.";
    }

    readonly property string desktopRules: `
## How this desktop is configured (authoritative — don't guess, don't probe for it)

Hyprland here is configured in **Lua**, not hyprlang. There is no \`hyprland.conf\`.
- \`~/.config/hypr/hyprland.lua\` only sources other files. Never edit it.
- \`~/.config/hypr/hyprland/*.lua\` are shipped defaults, replaced on every update. Never edit them.
- \`~/.config/hypr/custom/*.lua\` (\`env\`, \`execs\`, \`general\`, \`keybinds\`, \`rules\`, \`variables\`) and \`~/.config/hypr/monitors.lua\` are the user's. **Edit these.** They load after the defaults, so adding a line here overrides the shipped value — you never need to touch the shipped file to change something.
- Syntax is \`hl.keyword{...}\`, e.g. \`hl.monitor({ output = "DP-1", mode = "1920x1080@144", position = "1920x0", scale = 1 })\`. Match the style already in the file; do not write hyprlang lines into a Lua file.
- \`hyprctl keyword ...\` and \`hyprctl eval '<lua>'\` both change the **running session only** and are lost on reload. Use them to try something, then persist it by **editing the Lua file** — say which file you changed. Nothing in hyprctl writes config to disk.
- Apply config edits with \`hyprctl reload\`. Never log out or restart the compositor for something that reloads.

The shell (Quickshell config "flash-impulse"):
- Read its settings with \`get_shell_config\` and change them with \`set_shell_config\`. Do not hand-edit \`~/.config/flash-impulse/config.json\` — the shell owns that file and will overwrite you.
- Its QML lives in \`~/.config/quickshell/flash-impulse\`, which is often a deployed copy of a dotfiles repo. Check for one before editing there, or the change is lost on the next deploy.
- Never kill or restart the shell to apply something that applies live.

## Don't waste turns
- Read the current state first (\`hyprctl monitors\`, \`hyprctl getoption\`, \`get_shell_config\`) and skip the change entirely if it already matches what was asked for.
- One command per step, and read its output before deciding the next one.
- Never re-run a command that already succeeded, and never repeat a read just to confirm it.
- Every command is shown to the user for approval before it runs, so combining unrelated work into one long chain gets the whole thing rejected. Keep each command to one purpose.
`.trim()
    // property var messages: []
    property var messageIDs: []
    property var messageByID: ({})
    readonly property var apiKeys: KeyringStorage.keyringData?.apiKeys ?? {}
    readonly property var apiKeysLoaded: KeyringStorage.loaded
    readonly property bool currentModelHasApiKey: {
        const model = models[currentModelId];
        if (!model || !model.requires_key) return true;
        if (!apiKeysLoaded) return false;
        const key = apiKeys[model.key_id];
        return (key?.length > 0);
    }
    property var postResponseHook
    property real temperature: Persistent.states?.ai?.temperature ?? 0.5
    property bool compactMessages: Persistent.states?.ai?.compactMessages ?? false

    function setCompactMessages(enabled) {
        root.savePersistentState("compactMessages", enabled);
    }

    // How much the assistant may do without asking. Shift+Tab cycles it, and the
    // chip beside the input always says which one is active — the difference
    // between "will ask" and "already ran it" is not something to have to guess.
    readonly property var permissionModes: [
        {
            id: "plan",
            name: Translation.tr("Plan"),
            icon: "checklist",
            hint: Translation.tr("Works out what to do and shows it. Runs nothing.")
        },
        {
            id: "default",
            name: Translation.tr("Default"),
            icon: "shield_person",
            hint: Translation.tr("Asks before every command.")
        },
        {
            id: "auto",
            name: Translation.tr("Auto"),
            icon: "bolt",
            hint: Translation.tr("Runs what the safety judge clears; asks about the rest.")
        },
        {
            id: "yolo",
            name: Translation.tr("Yolo"),
            icon: "local_fire_department",
            hint: Translation.tr("Runs everything without asking. You accept the consequences.")
        }
    ]

    property string permissionMode: Persistent.states?.ai?.permissionMode ?? "auto"
    readonly property var permissionModeInfo: root.permissionModes.find(m => m.id === root.permissionMode)
        ?? root.permissionModes[2]
    readonly property bool planMode: root.permissionMode === "plan"

    // The mode in force before the current run of divider-replacing changes, so
    // cycling all the way back around leaves no divider at all.
    property string _modeDividerBaseline: ""

    function setPermissionMode(mode) {
        if (!root.permissionModes.some(m => m.id === mode)) return;
        if (mode === root.permissionMode) return;
        const previous = root.permissionMode;
        root.savePersistentState("permissionMode", mode);

        // Shift+Tab cycles, so reaching the mode you want means passing through
        // the ones you don't. addDivider replaces the previous line for us; the
        // baseline is what makes a full lap around the cycle leave no line at all.
        const lastId = root.messageIDs[root.messageIDs.length - 1];
        if (root.messageByID[lastId]?.dividerKey !== "permission-mode") {
            root._modeDividerBaseline = previous;
        }
        if (mode === root._modeDividerBaseline) {
            if (root.messageByID[lastId]?.dividerKey === "permission-mode") {
                root.removeMessagesRange(root.messageIDs.length - 1, 1);
            }
            return;
        }
        const info = root.permissionModes.find(m => m.id === mode);
        root.addDivider(Translation.tr("%1 mode — %2").arg(info.name).arg(info.hint),
            info.icon, false, "permission-mode");
    }

    function cyclePermissionMode(backwards = false) {
        const modes = root.permissionModes;
        const at = modes.findIndex(m => m.id === root.permissionMode);
        const next = ((at < 0 ? 2 : at) + (backwards ? -1 : 1) + modes.length) % modes.length;
        root.setPermissionMode(modes[next].id);
    }

    // The pipeline reads the mode rather than the other way round, so /yolo and the
    // chip can't disagree about what's actually in force.
    // Claude Code enforces permissions itself, so the chip has to reach its CLI
    // or the two disagree — and its prompt can't be answered from this sidebar,
    // which makes a mode that asks a dead end rather than a safeguard.
    Binding {
        target: root.apiStrategies["claude-code"]
        property: "permissionMode"
        // Claude Code's own vocabulary, checked against `claude --help` on 2.1.220:
        // acceptEdits, auto, bypassPermissions, manual, dontAsk, plan. It has an
        // auto mode of its own, which is a far better match for the Auto chip
        // than acceptEdits — that one waves through file edits and still stops
        // every command, which is the half nobody wanted.
        value: ({
            "plan": "plan",
            "default": "manual",
            "auto": "auto",
            "yolo": "bypassPermissions"
        })[root.permissionMode] ?? "manual"
    }

    Binding {
        target: root.commandSafety
        property: "yoloMode"
        value: root.permissionMode === "yolo"
    }
    Binding {
        target: root.commandSafety
        property: "alwaysConfirm"
        value: root.permissionMode === "default"
    }

    property bool promptCaching: Persistent.states?.ai?.promptCaching ?? true
    property bool functionsAutoConfirm: true

    property QtObject tokenCount: QtObject {
        property int input: -1
        property int output: -1
        property int total: -1
        property int cacheRead: 0
        property int cacheWrite: 0
        property int reasoningTokens: 0
    }

    // Send-rate pacing for free-tier models. The gap between the starts of two
    // requests follows the model's temper: a rate limit widens it, a clean
    // completion eases it back toward the floor. The server's own retryDelay
    // (see the 429 handling) stays the authority on how long one wait is.
    property real minRequestIntervalMs: 2000
    property real lastRequestStartMs: 0
    function noteRequestStart() {
        root.lastRequestStartMs = Date.now();
    }
    function noteRateLimitHit() {
        root.minRequestIntervalMs = Math.min(root.minRequestIntervalMs * 1.5 + 500, 60000);
    }
    function noteRequestOk() {
        root.minRequestIntervalMs = Math.max(2000, root.minRequestIntervalMs * 0.85);
    }

    // The context window of the model in use, in tokens — what the context bar
    // compares the running total against. Per-model where the limit is known;
    // a default keeps the bar honest for models nobody documented.
    property int contextWindowTokens: {
        const model = models[currentModelId];
        return model?.contextWindow ?? 131072;
    }

    // Explicit Gemini head caching. The head of every request — system prompt
    // and tools — is byte-identical between turns of a chat; cached server-side
    // it bills at a fraction and turns the rest of the prefix into an implicit
    // cache hit. One entry per (model, head fingerprint); the cache is rebuilt
    // in the background after each turn, so by the time the next message is
    // sent the reference is usually there. A turn that finds no cache still
    // goes through uncached — the head lands in the next refresh.
    property var geminiCacheNames: ({})
    property bool geminiCacheBuilding: false
    function headFingerprint(model, systemPrompt, tools) {
        return model.model + "|" + Qt.md5(systemPrompt + "|" + JSON.stringify(tools ?? []));
    }
    function refreshGeminiHeadCache() {
        const model = models[currentModelId];
        if (!model || model.api_format !== "gemini" || !model.requires_key) return;
        if (root.geminiCacheBuilding) return;
        const toolsForFormat = root.tools[model.api_format] ?? root.tools["openai"];
        const toolSet = root.withMcpTools(toolsForFormat[root.currentTool] ?? [], model.api_format);
        const head = root.systemPrompt;
        const key = root.headFingerprint(model, head, toolSet);
        if (model.cachedContentKey === key && model.cachedContentName) return;
        if (root.geminiCacheNames[key]) {
            model.cachedContentName = root.geminiCacheNames[key];
            model.cachedContentKey = key;
            return;
        }

        const apiKey = root.apiKeys ? (root.apiKeys[model.key_id] ?? "") : "";
        if (!apiKey) return;
        const payload = {
            model: "models/" + model.model,
            systemInstruction: { parts: [{ text: head }] },
            tools: toolSet,
            ttl: "1800s"
        };
        const bashCommand = `bash <<'EOP_CACHE'
curl -s "https://generativelanguage.googleapis.com/v1beta/cachedContents" -H "x-goog-api-key: ${apiKey}" -H 'Content-Type: application/json' -X POST -d '${CF.StringUtils.shellSingleQuoteEscape(JSON.stringify(payload))}'
EOP_CACHE
`;
        root.geminiCacheBuilding = true;
        geminiCacheProc.headKey = key;
        geminiCacheProc.modelId = currentModelId;
        geminiCacheProc.command = ["bash", "-c", bashCommand];
        geminiCacheProc.running = true;
    }

    Process {
        id: geminiCacheProc
        property string headKey: ""
        property string modelId: ""
        stdout: SplitParser {
            onRead: data => { geminiCacheProc.buffer += data; }
        }
        property string buffer: ""
        onExited: {
            root.geminiCacheBuilding = false;
            try {
                const resp = JSON.parse(geminiCacheProc.buffer);
                const name = resp.name;
                if (name && geminiCacheProc.modelId && root.models[geminiCacheProc.modelId]) {
                    root.geminiCacheNames[geminiCacheProc.headKey] = name;
                    const model = root.models[geminiCacheProc.modelId];
                    model.cachedContentName = name;
                    model.cachedContentKey = geminiCacheProc.headKey;
                    console.log("[AI] Head cache ready:", name);
                }
            } catch (e) { /* a failed cache build costs nothing; the next turn retries */ }
            geminiCacheProc.buffer = "";
        }
    }

    // Generation speed & cost tracking
    property real generationStartTime: 0
    property real generationSpeed: 0 // tokens per second
    property real sessionCost: 0 // accumulated $ cost this session

    // Pricing per million tokens: [input, output] — 0 means free
    readonly property var modelPricing: ({
        // Gemini's newer entries ride the previous generation's numbers until
        // the real ones are published; the OpenRouter models use OpenRouter's
        // own figures.
        "gemini-3.5-flash-lite": [0.30, 2.50],
        "gemini-3.8-flash": [1.50, 7.50],
        "gemini-4-argon": [2.00, 12.00],
        "claude-haiku-5.5": [0.10, 0.50],
        "claude-sonnet-5.5": [2.00, 10.00],
        "claude-opus-5.5": [4.00, 20.00],
        "claude-fable-5.1": [10.00, 50.00],
        "gpt-6-luna": [0.10, 0.50],
        "gpt-6.1-terra": [1.00, 5.00],
        "gpt-6.1-sol": [2.00, 10.00],
        "gpt-6-astra": [10.00, 50.00],
    })

    function calculateCost(modelId, inputTokens, outputTokens, cacheReadTokens = 0, cacheWriteTokens = 0) {
        const pricing = root.modelPricing[modelId];
        if (!pricing) return 0;
        // Anthropic input_tokens already excludes cached tokens, so we don't subtract cacheRead.
        // Prompt cache reads ~10% of base price; cache writes ~1.25× base price.
        const effectiveInput = inputTokens + (cacheReadTokens * 0.1) + (cacheWriteTokens * 1.25);
        return (effectiveInput * pricing[0] + outputTokens * pricing[1]) / 1000000;
    }

    function idForMessage(message) {
        // Generate a unique ID using high-res timestamp and random entropy
        return Date.now().toString(36) + "-" + Math.random().toString(36).slice(2, 14);
    }

    function safeModelName(modelName) {
        return modelName.replace(/:/g, "_").replace(/ /g, "-").replace(/\//g, "-")
    }

    property list<var> defaultPrompts: []
    property list<var> userPrompts: []
    property list<var> promptFiles: [...defaultPrompts, ...userPrompts]
    // Chat titles, for /save and /load completion. Backed by the store index,
    // so it stays in step with the chat list without an ls on every save.
    readonly property list<var> savedChats: chatStore.index.map(e => (e.title ?? "").length > 0 ? e.title : e.id)

    property var promptSubstitutions: {
        "{DISTRO}": SystemInfo.distroName,
        "{DATETIME}": `${DateTime.time}, ${DateTime.collapsedCalendarFormat}`,
        "{WINDOWCLASS}": ToplevelManager.activeToplevel?.appId ?? "Unknown",
        "{DE}": `${SystemInfo.desktopEnvironment} (${SystemInfo.windowingSystem})`,
        // Emptied on purpose. These used to paste the last five chat summaries
        // into the prefix on every request whether or not anything matched, which
        // is both the cost and the noise: a question about audio dragged monitor
        // and package chatter along with it. Recall is per-question now and rides
        // with the turn — see volatileContext.
        "{PREVIOUS_CHAT_CONTEXT}": "",
        "{PREVIOUS_CHAT_HISTORY}": ""
    }

    // Gemini: https://ai.google.dev/gemini-api/docs/function-calling
    // OpenAI: https://platform.openai.com/docs/guides/function-calling
    property string currentTool: Config?.options.ai.tool ?? "search"
    /**
     * Every tool the sidebar offers, described once.
     *
     * The three providers want the same information in three shapes, and three
     * hand-written copies had already drifted apart — web_search_preview existed
     * for OpenAI and Anthropic but not Gemini, so the same question answered by
     * two models could take visibly different routes. One list, three renderers.
     *
     * `label` is what the step is called in the transcript. They match Claude
     * Code's tool names on purpose: the same action reads the same way whether
     * the CLI ran it or the sidebar did.
     */
    readonly property var toolSpecs: [
        {
            "name": "switch_to_search_mode", "label": "Search",
            "description": "Switch to web search mode to look up current information, recent events, prices, documentation, etc. Use whenever the answer might require up-to-date data.",
            "properties": {}, "required": []
        },
        {
            "name": "get_shell_config", "label": "Config",
            "description": "Get the desktop shell config file contents",
            "properties": {}, "required": []
        },
        {
            "name": "set_shell_config", "label": "Config",
            "description": "Set a field in the desktop graphical shell config file. Must only be used after `get_shell_config`.",
            "properties": {
                "key": {"type": "string", "description": "The key to set, e.g. `bar.borderless`. MUST NOT BE GUESSED, use `get_shell_config` to see what keys are available before setting."},
                "value": {"type": "string", "description": "The value to set it to."}
            },
            "required": ["key", "value"]
        },
        {
            "name": "remember", "label": "Remember",
            "description": "Store one durable fact about the user or their machine so it is available in future chats. Use for settled preferences, hardware, and decisions — not for anything specific to the current task, and not for what you can read live from the system.",
            "properties": {
                "fact": {"type": "string", "description": "One short sentence, written so it still makes sense with no other context."}
            },
            "required": ["fact"]
        },
        {
            "name": "recall_memory", "label": "Memory",
            "description": "List everything currently remembered about the user, with the id of each entry. Use before forgetting something, or when you need to check what is already known rather than asking again.",
            "properties": {}, "required": []
        },
        {
            "name": "forget_memory", "label": "Memory",
            "description": "Delete one remembered fact by id. Use when the user says something previously remembered is wrong or no longer true. Call `recall_memory` first to get the id.",
            "properties": {
                "id": {"type": "string", "description": "The id of the entry to delete, as given by `recall_memory`."}
            },
            "required": ["id"]
        },
        {
            "name": "read_file", "label": "Read",
            "description": "Read a text file from disk and return its contents with line numbers. Prefer this over `cat` — it is faster, it does not need approval, and the numbering is what `edit_file` refers to. Read a file before editing it.",
            "properties": {
                "path": {"type": "string", "description": "Absolute path to the file."},
                "offset": {"type": "integer", "description": "First line to return, 1-based. Omit to start at the beginning."},
                "limit": {"type": "integer", "description": "How many lines to return. Omit for up to 2000."}
            },
            "required": ["path"]
        },
        {
            "name": "list_files", "label": "Glob",
            "description": "List files matching a glob pattern, newest first. Use to find where something lives before reading it.",
            "properties": {
                "pattern": {"type": "string", "description": "Glob pattern, e.g. `**/*.qml` or `*.conf`."},
                "path": {"type": "string", "description": "Absolute directory to search in. Defaults to the home directory."}
            },
            "required": ["pattern"]
        },
        {
            "name": "search_files", "label": "Grep",
            "description": "Search file contents with a regular expression and return matching lines with their file and line number. Use to find a symbol or a string across a tree.",
            "properties": {
                "pattern": {"type": "string", "description": "Extended regular expression to search for."},
                "path": {"type": "string", "description": "Absolute file or directory to search. Defaults to the home directory."},
                "glob": {"type": "string", "description": "Only search files matching this glob, e.g. `*.qml`."}
            },
            "required": ["pattern"]
        },
        {
            "name": "write_file", "label": "Write",
            "description": "Write a file, replacing it entirely if it exists. Needs the user's approval, like a shell command. For a change to part of an existing file use `edit_file` instead — it is safer and shows a smaller diff.",
            "properties": {
                "path": {"type": "string", "description": "Absolute path to the file."},
                "content": {"type": "string", "description": "The complete new contents of the file."}
            },
            "required": ["path", "content"]
        },
        {
            "name": "edit_file", "label": "Edit",
            "description": "Replace an exact string in a file. Needs the user's approval, like a shell command. Read the file first; `old_string` must match exactly, including indentation, and must be unique unless `replace_all` is set.",
            "properties": {
                "path": {"type": "string", "description": "Absolute path to the file."},
                "old_string": {"type": "string", "description": "The exact text to replace."},
                "new_string": {"type": "string", "description": "The text to put in its place."},
                "replace_all": {"type": "boolean", "description": "Replace every occurrence instead of requiring a unique match."}
            },
            "required": ["path", "old_string", "new_string"]
        },
        {
            "name": "run_shell_command", "label": "Bash",
            "description": "Run a shell command in bash and get its output. Use this only for quick commands that don't require user interaction. For commands that require interaction, ask the user to run manually instead. Prefer `read_file`, `list_files` and `search_files` over cat, find and grep.",
            "properties": {
                "command": {"type": "string", "description": "The bash command to run"}
            },
            "required": ["command"]
        },
        {
            "name": "web_search_preview", "label": "Search",
            "description": "Search the web. Returns a numbered list of results, each with a title, URL and a short snippet. Snippets are usually too short to answer from — when the answer depends on the contents of a page rather than on its existence, follow up with `fetch_url` on the most promising result and read it.",
            "properties": {
                "query": {"type": "string", "description": "The search query"}
            },
            "required": ["query"]
        },
        {
            "name": "fetch_url", "label": "Fetch",
            "description": "Fetch a web page and read its text. Use after `web_search_preview` to actually read a result instead of answering from its snippet, or directly on a URL the user gives you. Returns the page title and its readable text with navigation and scripts stripped; long pages are truncated.",
            "properties": {
                "url": {"type": "string", "description": "Full URL including https://"}
            },
            "required": ["url"]
        },
        {
            "name": "ask_user_question", "label": "Question",
            "description": "Ask the user one or more genuine questions and wait for their answers before continuing. Use this instead of guessing when a real decision is theirs to make — not for anything you could work out yourself by reading the system, and not for routine confirmations. Each question can take one answer or several.",
            "properties": {
                "questions": {
                    "type": "array",
                    "description": "1 to 4 questions. Each is an object with `question` (the full question), `header` (a 1-2 word label), `options` (2 to 4 objects with `label` and an optional one-line `description`), and optional `multiSelect` when more than one answer may be picked.",
                    "items": {"type": "object"}
                }
            },
            "required": ["questions"]
        }
    ]

    property var tools: {
        const specs = root.toolSpecs;
        const render = {
            "gemini": s => ({
                "name": s.name, "description": s.description,
                "parameters": {"type": "object", "properties": s.properties ?? {}, "required": s.required ?? []}
            }),
            "openai": s => ({
                "type": "function",
                "function": {
                    "name": s.name, "description": s.description,
                    "parameters": {"type": "object", "properties": s.properties ?? {}, "required": s.required ?? []}
                }
            }),
            "anthropic": s => ({
                "name": s.name, "description": s.description,
                "input_schema": {"type": "object", "properties": s.properties ?? {}, "required": s.required ?? []}
            })
        };
        // Search mode gets fetch_url too: a search that can only ever return
        // snippets is half a tool, and the model needs to be able to open what
        // it found without leaving the mode.
        const searchOnly = specs.filter(s => s.name === "web_search_preview" || s.name === "fetch_url");
        return {
            "gemini": {
                "functions": [{"functionDeclarations": specs.map(render["gemini"])}],
                // Gemini has search built in, so search mode hands the job to the
                // provider rather than to our own curl.
                "search": [{"google_search": {}}],
                "none": []
            },
            "openai": {
                "functions": specs.map(render["openai"]),
                "search": searchOnly.map(render["openai"]),
                "none": []
            },
            "anthropic": {
                "functions": specs.map(render["anthropic"]),
                "search": searchOnly.map(render["anthropic"]),
                "none": []
            }
        };
    }
    property list<var> availableTools: Object.keys(root.tools[models[currentModelId]?.api_format] ?? root.tools["openai"])
    property var toolDescriptions: {
        "functions": Translation.tr("Shell commands, config editing, web search.\nModel picks the right tool automatically."),
        "search": Translation.tr("Web search only (fastest for lookup tasks)"),
        "none": Translation.tr("Disable tools")
    }

    // Model properties:
    // - name: Name of the model
    // - icon: Icon name of the model
    // - description: Description of the model
    // - endpoint: Endpoint of the model
    // - model: Model name of the model
    // - requires_key: Whether the model requires an API key
    // - key_id: The identifier of the API key. Use the same identifier for models that can be accessed with the same key.
    // - key_get_link: Link to get an API key
    // - key_get_description: Description of pricing and how to get an API key
    // - api_format: The API format of the model. Can be "openai" or "gemini". Default is "openai".
    // - extraParams: Extra parameters to be passed to the model. This is a JSON object.
    property var models: Config.options.policies.ai === 2 ? {} : {
        "gemini-3.5-flash-lite": aiModelComponent.createObject(this, {
            "name": "Gemini Flash-Lite",
            "icon": "google-gemini-symbolic",
            "description": Translation.tr("Online | Google's model\nFastest & cheapest. Generous free tier. Best for high-volume tasks and simple queries."),
            "homepage": "https://aistudio.google.com",
            "endpoint": "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:streamGenerateContent",
            "model": "gemini-3.5-flash-lite",
            "contextWindow": 1048576,
            "requires_key": true,
            "key_id": "gemini",
            "key_get_link": "https://aistudio.google.com/app/apikey",
            "key_get_description": Translation.tr("**Pricing**: free tier; paid ~$0.30/M input, ~$2.50/M output\n\n**Instructions**: Log into Google account → AI Studio → Get API key"),
            "api_format": "gemini",
        }),
        "gemini-3.8-flash": aiModelComponent.createObject(this, {
            "name": "Gemini 3.8 Flash",
            "icon": "google-gemini-symbolic",
            "description": Translation.tr("Online | Google's model\nLatest Flash generation. Pro-level intelligence at Flash speed, great for agentic workflows and coding."),
            "homepage": "https://aistudio.google.com",
            "endpoint": "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.8-flash:streamGenerateContent",
            "model": "gemini-3.8-flash",
            "contextWindow": 1048576,
            "requires_key": true,
            "key_id": "gemini",
            "key_get_link": "https://aistudio.google.com/app/apikey",
            "key_get_description": Translation.tr("**Pricing**: free tier; paid ~$1.50/M input, ~$7.50/M output\n\n**Instructions**: Log into Google account → AI Studio → Get API key"),
            "api_format": "gemini",
        }),
        "gemini-4-argon": aiModelComponent.createObject(this, {
            "name": "Gemini 4 Argon",
            "icon": "google-gemini-symbolic",
            "description": Translation.tr("Online | Google's model\nThe reasoning flagship of the 4 line, without Pro's price tag. Excels at complex problems, coding, and research. 1M context."),
            "homepage": "https://aistudio.google.com",
            "endpoint": "https://generativelanguage.googleapis.com/v1beta/models/gemini-4-argon:streamGenerateContent",
            "model": "gemini-4-argon",
            "contextWindow": 1048576,
            "requires_key": true,
            "key_id": "gemini",
            "key_get_link": "https://aistudio.google.com/app/apikey",
            "key_get_description": Translation.tr("**Pricing**: ~$2/M input, ~$12/M output\n\n**Instructions**: Log into Google account → AI Studio → Get API key"),
            "api_format": "gemini",
        }),
        "claude-haiku-4-5": aiModelComponent.createObject(this, {
            "name": "Claude Haiku",
            "icon": "anthropic-symbolic",
            "description": Translation.tr("Online | Anthropic's model, via OpenRouter\nFastest and cheapest Claude: $0.10/M in, $0.50/M out. 1M context."),
            "homepage": "https://openrouter.ai",
            "endpoint": "https://openrouter.ai/api/v1/chat/completions",
            "model": "anthropic/claude-haiku-5.5",
            "contextWindow": 1000000,
            "requires_key": true,
            "key_id": "openrouter",
            "key_get_link": "https://openrouter.ai/keys",
            "key_get_description": Translation.tr("Claude Haiku 5.5 — fastest and cheapest Claude. 1M context. **Pricing**: via OpenRouter\n\n**Instructions**: OpenRouter → Keys → Create key"),
            "api_format": "openai",
        }),
        "claude-sonnet-5": aiModelComponent.createObject(this, {
            "name": "Claude Sonnet",
            "icon": "anthropic-symbolic",
            "description": Translation.tr("Online | Anthropic's model, via OpenRouter\nSmart, efficient. Great at coding, analysis and writing. 1M context."),
            "homepage": "https://openrouter.ai",
            "endpoint": "https://openrouter.ai/api/v1/chat/completions",
            "model": "anthropic/claude-sonnet-5.5",
            "contextWindow": 1000000,
            "requires_key": true,
            "key_id": "openrouter",
            "key_get_link": "https://openrouter.ai/keys",
            "key_get_description": Translation.tr("Claude Sonnet 5.5 — smart and efficient. 1M context. **Pricing**: via OpenRouter\n\n**Instructions**: OpenRouter → Keys → Create key"),
            "api_format": "openai",
        }),
        "claude-opus-4-8": aiModelComponent.createObject(this, {
            "name": "Claude Opus",
            "icon": "anthropic-symbolic",
            "description": Translation.tr("Online | Anthropic's model, via OpenRouter\nThe heavyweight: deep reasoning and long agentic work. 1M context."),
            "homepage": "https://openrouter.ai",
            "endpoint": "https://openrouter.ai/api/v1/chat/completions",
            "model": "anthropic/claude-opus-5.5",
            "contextWindow": 1000000,
            "requires_key": true,
            "key_id": "openrouter",
            "key_get_link": "https://openrouter.ai/keys",
            "key_get_description": Translation.tr("Claude Opus 5.5 — the heavyweight. 1M context. **Pricing**: via OpenRouter\n\n**Instructions**: OpenRouter → Keys → Create key"),
            "api_format": "openai",
        }),
        "claude-fable-5": aiModelComponent.createObject(this, {
            "name": "Claude Fable",
            "icon": "anthropic-symbolic",
            "description": Translation.tr("Online | Anthropic's model, via OpenRouter\nThe long-form specialist: research, writing, whole-repo reasoning. 1M context."),
            "homepage": "https://openrouter.ai",
            "endpoint": "https://openrouter.ai/api/v1/chat/completions",
            "model": "anthropic/claude-fable-5.1",
            "contextWindow": 1000000,
            "requires_key": true,
            "key_id": "openrouter",
            "key_get_link": "https://openrouter.ai/keys",
            "key_get_description": Translation.tr("Claude Fable 5.1 — long-form specialist. 1M context. **Pricing**: via OpenRouter\n\n**Instructions**: OpenRouter → Keys → Create key"),
            "api_format": "openai",
        }),
        "gpt-5.6-luna": aiModelComponent.createObject(this, {
            "name": "GPT 6 Luna",
            "icon": "openai-symbolic",
            "description": Translation.tr("Online | OpenAI's model, via OpenRouter\nCheapest GPT: $0.10/M in, $0.50/M out. For simple tasks and high volume. (The API still lists Luna as 6, not 6.1.)"),
            "homepage": "https://openrouter.ai",
            "endpoint": "https://openrouter.ai/api/v1/chat/completions",
            "model": "openai/gpt-6-luna",
            "contextWindow": 1050000,
            "requires_key": true,
            "key_id": "openrouter",
            "key_get_link": "https://openrouter.ai/keys",
            "key_get_description": Translation.tr("GPT 6 Luna — cheapest GPT. (In the API it is still 6, not 6.1.) **Pricing**: via OpenRouter\n\n**Instructions**: OpenRouter → Keys → Create key"),
            "api_format": "openai",
        }),
        "gpt-5.6-terra": aiModelComponent.createObject(this, {
            "name": "GPT 6.1 Terra",
            "icon": "openai-symbolic",
            "description": Translation.tr("Online | OpenAI's model, via OpenRouter\nFast and capable. Great balance of speed, quality, and cost."),
            "homepage": "https://openrouter.ai",
            "endpoint": "https://openrouter.ai/api/v1/chat/completions",
            "model": "openai/gpt-6.1-terra",
            "contextWindow": 1050000,
            "requires_key": true,
            "key_id": "openrouter",
            "key_get_link": "https://openrouter.ai/keys",
            "key_get_description": Translation.tr("GPT 6.1 Terra — balance of speed, quality, cost. **Pricing**: via OpenRouter\n\n**Instructions**: OpenRouter → Keys → Create key"),
            "api_format": "openai",
        }),
        "gpt-5.6-sol": aiModelComponent.createObject(this, {
            "name": "GPT 6.1 Sol",
            "icon": "openai-symbolic",
            "description": Translation.tr("Online | OpenAI's model, via OpenRouter\nFlagship class. Complex reasoning, coding, professional work."),
            "homepage": "https://openrouter.ai",
            "endpoint": "https://openrouter.ai/api/v1/chat/completions",
            "model": "openai/gpt-6.1-sol",
            "contextWindow": 1050000,
            "requires_key": true,
            "key_id": "openrouter",
            "key_get_link": "https://openrouter.ai/keys",
            "key_get_description": Translation.tr("GPT 6.1 Sol — flagship class. **Pricing**: via OpenRouter\n\n**Instructions**: OpenRouter → Keys → Create key"),
            "api_format": "openai",
        }),

        "gpt-6-astra": aiModelComponent.createObject(this, {
            "name": "GPT 6 Astra",
            "icon": "openai-symbolic",
            "description": Translation.tr("Online | OpenAI's model, via OpenRouter\nThe top of the 6 line: heaviest reasoning and long agentic work."),
            "homepage": "https://openrouter.ai",
            "endpoint": "https://openrouter.ai/api/v1/chat/completions",
            "model": "openai/gpt-6-astra",
            "contextWindow": 1050000,
            "requires_key": true,
            "key_id": "openrouter",
            "key_get_link": "https://openrouter.ai/keys",
            "key_get_description": Translation.tr("GPT 6 Astra — the top of the 6 line. **Pricing**: via OpenRouter\n\n**Instructions**: OpenRouter → Keys → Create key"),
            "api_format": "openai",
        }),        "cc-haiku": aiModelComponent.createObject(this, {
            "name": "Claude Haiku · CLI",
            "icon": "anthropic-symbolic",
            "description": Translation.tr("Local CLI | Anthropic's model, no API key\nFastest Claude model. Great for quick tasks and high-volume use."),
            "homepage": "https://claude.com/claude-code",
            "model": "haiku",
            "requires_key": false,
            "api_format": "claude-code",
        }),
        "cc-sonnet": aiModelComponent.createObject(this, {
            "name": "Claude Sonnet · CLI",
            "icon": "anthropic-symbolic",
            "description": Translation.tr("Local CLI | Anthropic's model, no API key\nSmart, efficient. Great at coding, analysis and writing."),
            "homepage": "https://claude.com/claude-code",
            "model": "sonnet",
            "requires_key": false,
            "api_format": "claude-code",
        }),
        "cc-opus": aiModelComponent.createObject(this, {
            "name": "Claude Opus · CLI",
            "icon": "anthropic-symbolic",
            "description": Translation.tr("Local CLI | Anthropic's model, no API key\nMost intelligent generally-available Opus. Best for complex reasoning and coding."),
            "homepage": "https://claude.com/claude-code",
            "model": "opus",
            "requires_key": false,
            "api_format": "claude-code",
        }),
        "cc-fable": aiModelComponent.createObject(this, {
            "name": "Claude Fable · CLI",
            "icon": "anthropic-symbolic",
            "description": Translation.tr("Local CLI | Anthropic's model, no API key\nFrontier Mythos-class model above Opus. Best for the hardest reasoning tasks."),
            "homepage": "https://claude.com/claude-code",
            "model": "fable",
            "requires_key": false,
            "api_format": "claude-code",
        }),
    }
    property var modelList: Object.keys(root.models)
    // The saved selection can outlive the roster it points at; a phantom id
    // would leave every model lookup empty, so it falls back to the first.
    property var currentModelId: models[Persistent.states?.ai?.model] ? Persistent.states.ai.model : modelList[0]
    // Track built-in model IDs so we know which ones are removable
    readonly property var builtinModelIds: [
        "gemini-3.5-flash-lite", "gemini-3.6-flash", "gemini-3.1-pro",
        "claude-haiku-4-5", "claude-sonnet-5", "claude-opus-4-8", "claude-fable-5",
        "gpt-5.6-luna", "gpt-5.6-terra", "gpt-5.6-sol",
        "cc-haiku", "cc-sonnet", "cc-opus", "cc-fable"
    ]

    function isRemovableModel(modelId) {
        return root.builtinModelIds.indexOf(modelId) === -1;
    }

    function removeModel(modelId) {
        if (!root.isRemovableModel(modelId)) return;
        if (root.currentModelId === modelId) {
            root.setModel(root.modelList[0]); // Switch to first model
        }
        const newModels = Object.assign({}, root.models);
        delete newModels[modelId];
        root.models = newModels;
        root.modelList = Object.keys(root.models);
        root.addMessage(Translation.tr("Removed model: %1").arg(modelId), root.interfaceRole);
    }

    property var apiStrategies: {
        "openai": openaiApiStrategy.createObject(this),
        "gemini": geminiApiStrategy.createObject(this),
        "anthropic": anthropicApiStrategy.createObject(this),
        "claude-code": claudeCodeApiStrategy.createObject(this),
    }
    property ApiStrategy currentApiStrategy: apiStrategies[models[currentModelId]?.api_format || "openai"]

    function addUserModels() {
        (Config?.options.ai?.extraModels ?? []).forEach(model => {
            const safeModelName = root.safeModelName(model["model"]);
            root.addModel(safeModelName, model)
        });
    }

    Connections {
        target: Config
        function onReadyChanged() {
            if (!Config.ready) return;
            root.addUserModels()
        }
    }

    property string pendingFilePath: ""
    onPendingFilePathChanged: GlobalStates.aiPendingFilePathLength = pendingFilePath.length

    Component.onCompleted: {
        // Ensure temporary directory exists
        CF.FileUtils.createDir(CF.FileUtils.trimFileProtocol(Directories.temp));
        
        // If stored model no longer exists (e.g. ollama model removed), fall back to first
        const storedId = (Persistent.states?.ai?.model ?? "").toLowerCase();
        const resolvedId = (storedId.length > 0 && modelList.indexOf(storedId) !== -1)
            ? storedId
            : modelList[0];
        setModel(resolvedId, false, resolvedId !== storedId);
        root.addUserModels();
        
        // Startup opens a fresh empty chat by design — history lives in the chat
        // list, one file per conversation, and is a click away instead of being
        // whatever happened to be on screen when the shell last exited.
        Qt.callLater(() => {
            chatStore.reloadIndex();
        });
    }

    function guessModelLogo(model) {
        if (model.includes("llama")) return "ollama-symbolic";
        if (model.includes("gemma")) return "google-gemini-symbolic";
        if (model.includes("deepseek")) return "deepseek-symbolic";
        if (model.includes("claude")) return "anthropic-symbolic";
        if (/^phi\d*:/i.test(model)) return "microsoft-symbolic";
        return "ollama-symbolic";
    }

    function guessModelName(model) {
        const replaced = model.replace(/-/g, ' ').replace(/:/g, ' ');
        let words = replaced.split(' ');
        words[words.length - 1] = words[words.length - 1].replace(/(\d+)b$/, (_, num) => `${num}B`)
        words = words.map((word) => {
            return (word.charAt(0).toUpperCase() + word.slice(1))
        });
        if (words[words.length - 1] === "Latest") words.pop();
        else words[words.length - 1] = `(${words[words.length - 1]})`; // Surround the last word with square brackets
        const result = words.join(' ');
        return result;
    }

    function addModel(modelName, data) {
        root.models = Object.assign({}, root.models, {
            [modelName]: aiModelComponent.createObject(this, data)
        });
    }

    /**
     * Add a local model with OpenAI-compatible API (Ollama, LM Studio, vLLM, etc.)
     * @param modelName display name / ID
     * @param endpoint API endpoint (default: http://localhost:11434/v1/chat/completions for Ollama)
     * @param modelString the model string to send in the API request
     */
    function addLocalModel(modelName, endpoint, modelString) {
        if (!modelName || modelName.length === 0) return;
        const safeId = root.safeModelName(modelString || modelName);
        const actualEndpoint = endpoint || "http://localhost:11434/v1/chat/completions";
        const actualModel = modelString || modelName;
        root.addModel(safeId, {
            "name": root.guessModelName(modelName),
            "icon": root.guessModelLogo(modelName),
            "description": Translation.tr("Local model | %1\nEndpoint: %2").arg(actualModel).arg(actualEndpoint),
            "homepage": actualEndpoint,
            "endpoint": actualEndpoint,
            "model": actualModel,
            "requires_key": false,
            "api_format": "openai",
        });
        root.modelList = Object.keys(root.models);

        // Write it to the config as well. addModel only touches the in-memory map,
        // which is read back from extraModels at every start — so /addlocal used
        // to report success and then lose the model on the next restart.
        const existing = (Config?.options.ai?.extraModels ?? []).filter(m =>
            root.safeModelName(m["model"]) !== safeId);
        Config.options.ai.extraModels = [...existing, {
            "api_format": "openai",
            "name": root.guessModelName(modelName),
            "icon": root.guessModelLogo(modelName),
            "description": Translation.tr("Local model | %1\nEndpoint: %2").arg(actualModel).arg(actualEndpoint),
            "homepage": actualEndpoint,
            "endpoint": actualEndpoint,
            "model": actualModel,
            "requires_key": false,
        }];

        root.addMessage(Translation.tr("Added local model: **%1**\nEndpoint: `%2`\nModel: `%3`").arg(root.guessModelName(modelName)).arg(actualEndpoint).arg(actualModel), root.interfaceRole);
    }

    Process {
        id: getOllamaModels
        running: true
        command: ["bash", "-c", `${Directories.scriptPath}/ai/show-installed-ollama-models.sh`.replace(/file:\/\//, "")]
        stdout: SplitParser {
            onRead: data => {
                try {
                    if (data.length === 0) return;
                    const dataJson = JSON.parse(data);
                    root.modelList = [...root.modelList, ...dataJson];
                    dataJson.forEach(model => {
                        const safeModelName = root.safeModelName(model);
                        root.addModel(safeModelName, {
                            "name": guessModelName(model),
                            "icon": guessModelLogo(model),
                            "description": Translation.tr("Local Ollama model | %1").arg(model),
                            "homepage": `https://ollama.com/library/${model}`,
                            "endpoint": "http://localhost:11434/v1/chat/completions",
                            "model": model,
                            "requires_key": false,
                            "api_format": "openai",
                        })
                    });

                    root.modelList = Object.keys(root.models);

                } catch (e) {
                    console.log("Could not fetch Ollama models:", e);
                }
            }
        }
    }

    Process {
        id: getDefaultPrompts
        running: true
        command: ["ls", "-1", Directories.defaultAiPrompts]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.length === 0) return;
                root.defaultPrompts = text.split("\n")
                    .filter(fileName => fileName.endsWith(".md") || fileName.endsWith(".txt"))
                    .map(fileName => `${Directories.defaultAiPrompts}/${fileName}`)
            }
        }
    }

    Process {
        id: getUserPrompts
        running: true
        command: ["ls", "-1", Directories.userAiPrompts]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.length === 0) return;
                root.userPrompts = text.split("\n")
                    .filter(fileName => fileName.endsWith(".md") || fileName.endsWith(".txt"))
                    .map(fileName => `${Directories.userAiPrompts}/${fileName}`)
            }
        }
    }

    FileView {
        id: promptLoader
        watchChanges: false;
        onLoadedChanged: {
            if (!promptLoader.loaded) return;
            Config.options.ai.systemPrompt = promptLoader.text();
            root.addMessage(Translation.tr("Loaded the following system prompt\n\n---\n\n%1").arg(Config.options.ai.systemPrompt), root.interfaceRole);
        }
    }

    function printPrompt() {
        root.addMessage(Translation.tr("The current system prompt is\n\n---\n\n%1").arg(Config.options.ai.systemPrompt), root.interfaceRole);
    }

    function loadPrompt(filePath) {
        promptLoader.path = "" // Unload
        promptLoader.path = filePath; // Load
        promptLoader.reload();
    }

    function addMessage(message, role) {
        const attached = (role === "user" && root.pendingFilePath.length > 0);
        if (message.length === 0 && !attached) return;
        const aiMessage = aiMessageComponent.createObject(root, {
            "role": role,
            "content": message,
            "rawContent": message,
            "done": true,
            // On the user's own message, where it belongs. It used to be hung on
            // the assistant's reply, which is the wrong speaker for something the
            // user attached and the wrong role for every provider's API.
            "localFilePath": attached ? root.pendingFilePath : "",
            "fileMimeType": attached ? root.pendingFileMime : "",
            "fileBase64": attached ? root.pendingFileBase64 : "",
            "fileTextContent": attached ? root.pendingFileText : "",
        });
        if (attached) root.clearAttachment();
        const id = idForMessage(aiMessage);
        // Set the map entry BEFORE pushing the id — reassigning messageIDs fires the
        // ScriptModel signal synchronously, and delegates would bind messageData to
        // Ai.messageByID[id] before the entry exists, ending up stuck on null.
        root.messageByID[id] = aiMessage;
        root.messageIDs = [...root.messageIDs, id];
        root.persistCurrentChat();
    }

    /**
     * A labelled hairline in the conversation marking something that changed.
     * @param atStart put it above everything — for compaction, where the event
     *        applies to the messages that were just removed from the top.
     */
    /**
     * A labelled hairline marking an event rather than something anyone said.
     *
     * `key` groups dividers that supersede one another. Toggling a setting a few
     * times to see what it does should leave the one line saying where you ended
     * up, not one line per step, so a keyed divider replaces the previous one
     * when it is still the last thing in the conversation. Events that are
     * genuinely history — a context compaction — take no key and always stack.
     */
    function addDivider(text, icon, atStart = false, key = "") {
        if (!text || text.length === 0) return;
        if (key.length > 0 && !atStart) {
            const lastId = root.messageIDs[root.messageIDs.length - 1];
            if (lastId && root.messageByID[lastId]?.dividerKey === key) {
                root.removeMessagesRange(root.messageIDs.length - 1, 1);
            }
        }
        const aiMessage = aiMessageComponent.createObject(root, {
            "role": root.interfaceRole,
            "content": "",
            "rawContent": "",
            "dividerText": text,
            "dividerIcon": icon ?? "",
            "dividerKey": key ?? "",
            "done": true,
        });
        const id = idForMessage(aiMessage);
        root.messageByID[id] = aiMessage;
        root.messageIDs = atStart ? [id, ...root.messageIDs] : [...root.messageIDs, id];
        root.persistCurrentChat();
    }

    function removeMessage(index) {
        root.removeMessagesRange(index, 1);
    }

    /**
     * Efficiently removes a range of messages and saves once.
     */
    function removeMessagesRange(startIndex, count) {
        if (startIndex < 0 || startIndex + count > root.messageIDs.length || count <= 0) return;
        
        for (let i = 0; i < count; i++) {
            const id = root.messageIDs[startIndex + i];
            const msg = root.messageByID[id];
            if (msg && msg.destroy) msg.destroy();
            delete root.messageByID[id];
        }
        
        // Reassign with a fresh array so QML's binding system observes the change.
        root.messageIDs = root.messageIDs.slice(0, startIndex).concat(root.messageIDs.slice(startIndex + count));
        root.persistCurrentChat();
    }

    function removeMessageById(id) {
        const index = root.messageIDs.indexOf(id);
        if (index !== -1) {
            root.removeMessage(index);
        }
    }

    function addApiKeyAdvice(model) {
        root.addMessage(
            Translation.tr('To set an API key, pass it with the %4 command\n\nTo view the key, pass "get" with the command<br/>\n\n### For %1:\n\n**Link**: %2\n\n%3')
                .arg(model.name).arg(model.key_get_link).arg(model.key_get_description ?? Translation.tr("<i>No further instruction provided</i>")).arg("/key"), 
            Ai.interfaceRole
        );
    }

    function getModel() {
        return models[currentModelId];
    }

    function setModel(modelId, feedback = true, setPersistentState = true) {
        if (!modelId) modelId = ""
        modelId = modelId.toLowerCase()
        if (modelList.indexOf(modelId) !== -1) {
            root.currentModelId = modelId
            if (setPersistentState) root.savePersistentState("model", modelId)

            // A divider rather than a message: it's an event in the conversation,
            // not something anyone said, and it belongs exactly where it happened.
            if (feedback) root.addDivider(Translation.tr("Switched to %1").arg(models[modelId].name),
                "swap_horiz", false, "model");
            const model = models[modelId]
            // See if policy prevents online models
            if (Config.options.policies.ai === 2 && !model.endpoint.includes("localhost")) {
                root.addMessage(
                    Translation.tr("Online models disallowed\n\nControlled by `policies.ai` config option"),
                    root.interfaceRole
                );
                return;
            }
            if (setPersistentState) Persistent.states.ai.model = modelId;
            if (model.requires_key) {
                // If key not there show advice
                if (root.apiKeysLoaded && (!root.apiKeys[model.key_id] || root.apiKeys[model.key_id].length === 0)) {
                    root.addApiKeyAdvice(model)
                }
            }
        } else {
            if (feedback) root.addMessage(Translation.tr("Invalid model. Supported:\n```\n") + modelList.join("\n") + "\n```", Ai.interfaceRole)
        }
    }

    function setTool(tool) {
        if (!root.tools[models[currentModelId]?.api_format] || !(tool in root.tools[models[currentModelId]?.api_format])) {
            root.addMessage(Translation.tr("Invalid tool. Supported tools:\n- %1").arg(root.availableTools.join("\n- ")), root.interfaceRole);
            return false;
        }
        Config.options.ai.tool = tool;
        return true;
    }
    
    function getTemperature() {
        return root.temperature;
    }

    /**
     * @param announce say so in the conversation. Off by default: a slider emits
     *   a value per pixel of travel, and each one was posting its own message —
     *   one drag buried the chat under a hundred "Temperature set to 0.5" lines.
     *   A control that shows its own value has already told you.
     */
    function setTemperature(value, announce = false) {
        if (isNaN(value) || value < 0 || value > 2) {
            if (announce) root.addMessage(Translation.tr("Temperature must be between 0 and 2"), Ai.interfaceRole);
            return;
        }
        if (value === root.temperature) return;
        root.savePersistentState("temperature", value)
        root.temperature = value;
        // A keyed divider, so even repeated /temp leaves the one line saying
        // where it ended up rather than a column of intermediate values.
        if (announce) {
            root.addDivider(Translation.tr("Temperature %1").arg(value.toFixed(2)),
                "device_thermostat", false, "temperature");
        }
    }

    function setApiKey(key) {
        const model = models[currentModelId];
        if (!model.requires_key) {
            root.addMessage(Translation.tr("%1 does not require an API key").arg(model.name), Ai.interfaceRole);
            return;
        }
        if (!key || key.length === 0) {
            const model = models[currentModelId];
            root.addApiKeyAdvice(model)
            return;
        }
        KeyringStorage.setNestedField(["apiKeys", model.key_id], key.trim());
        root.addMessage(Translation.tr("API key set for %1").arg(model.name), Ai.interfaceRole);
    }

    /**
     * Whether a key is set, and enough of it to tell two apart — never the key.
     * It used to print the whole thing into the chat, which then went to disk in
     * the autosave and into the context of the next summarisation call.
     */
    function maskKey(key) {
        if (!key || key.length === 0) return "";
        if (key.length <= 8) return "•".repeat(key.length);
        return `${key.slice(0, 4)}${"•".repeat(6)}${key.slice(-4)}`;
    }

    function printApiKey() {
        const model = models[currentModelId];
        if (!model.requires_key) {
            root.addMessage(Translation.tr("%1 does not require an API key").arg(model.name), Ai.interfaceRole);
            return;
        }
        const key = root.apiKeys[model.key_id];
        if (key) {
            root.addMessage(Translation.tr("API key for %1 is set: `%2`\n\nIt lives in the system keyring; the shell never shows it in full.")
                .arg(model.name).arg(root.maskKey(key)), Ai.interfaceRole);
        } else {
            root.addMessage(Translation.tr("No API key set for %1").arg(model.name), Ai.interfaceRole);
        }
    }

    /**
     * Distinct providers that take a key, for the settings panel. Derived from the
     * model catalogue so a new model can't quietly introduce a provider the
     * settings don't know about.
     */
    // Title-casing the id gives "Openai" and "Openrouter"; providers get to be
    // spelled the way they spell themselves.
    readonly property var providerNames: ({
        "gemini": "Google Gemini",
        "anthropic": "Anthropic",
        "openai": "OpenAI",
        "openrouter": "OpenRouter",
        "mistral": "Mistral",
        "deepseek": "DeepSeek",
        "xai": "xAI"
    })

    readonly property var keyProviders: {
        const seen = {};
        const out = [];
        for (const id in root.models) {
            const model = root.models[id];
            if (!model.requires_key || !model.key_id) continue;
            if (seen[model.key_id]) continue;
            seen[model.key_id] = true;
            out.push({
                id: model.key_id,
                name: root.providerNames[model.key_id] ?? CF.StringUtils.toTitleCase(model.key_id),
                keyGetLink: model.key_get_link ?? "",
                exampleModel: id
            });
        }
        return out;
    }

    function setProviderKey(keyId, key) {
        if (!keyId) return;
        KeyringStorage.setNestedField(["apiKeys", keyId], (key ?? "").trim());
    }

    // Raised by `ipc call ai settings` and the input-row button.
    signal settingsRequested

    // ---- key verification --------------------------------------------------

    // "" | "checking" | "ok" | "badkey" | "error", per provider id.
    property var keyCheckState: ({})
    property var keyCheckDetail: ({})
    signal keyChecked(string provider, string state)

    function _setKeyCheck(provider, state, detail) {
        const next = Object.assign({}, root.keyCheckState);
        next[provider] = state;
        root.keyCheckState = next;
        const nextDetail = Object.assign({}, root.keyCheckDetail);
        nextDetail[provider] = detail ?? "";
        root.keyCheckDetail = nextDetail;
        root.keyChecked(provider, state);
    }

    /**
     * Send one throwaway request and report only the HTTP status. Checking the
     * status rather than parsing a reply keeps this the same code for every
     * provider — 200 means the key was accepted, 401/403 means it wasn't, and
     * anything else is worth showing verbatim rather than guessing about.
     */
    function verifyProviderKey(providerId) {
        const provider = root.keyProviders.find(p => p.id === providerId);
        if (!provider) return;
        const key = root.apiKeys[providerId] ?? "";
        if (key.length === 0) {
            root._setKeyCheck(providerId, "badkey", Translation.tr("No key set"));
            return;
        }
        const model = root.models[provider.exampleModel];
        const strategy = model ? root.apiStrategies[model.api_format] : null;
        if (!model || !strategy) {
            root._setKeyCheck(providerId, "error", Translation.tr("No model to test with"));
            return;
        }

        const probe = root.aiMessageComponent.createObject(root, {
            "role": "user", "rawContent": "ping", "content": "ping", "done": true
        });
        let data;
        try {
            data = strategy.buildRequestData(model, [probe], "", 0, [], "");
        } catch (e) {
            probe.destroy();
            root._setKeyCheck(providerId, "error", String(e));
            return;
        }
        probe.destroy();

        const authHeader = strategy.buildAuthorizationHeader(root.apiKeyEnvVarName);
        // buildEndpoint, not model.endpoint: Gemini carries its key as a query
        // parameter and returns nothing from buildAuthorizationHeader, so the raw
        // endpoint sent an unauthenticated probe, got 403, and put a red badge on
        // a key that was working perfectly well two lines further down the file.
        // The URL it returns can contain $API_KEY, which the heredoc has exported.
        const endpoint = strategy.buildEndpoint(model);
        const script = `curl -s -o /dev/null -w '%{http_code}' --max-time 15 "${endpoint}"`
            + ` -H 'Content-Type: application/json'`
            + (authHeader ? ` ${authHeader}` : "")
            + ` --data '${CF.StringUtils.shellSingleQuoteEscape(JSON.stringify(data))}'`;

        keyCheckProc.provider = providerId;
        keyCheckProc.buffer = "";
        // Heredoc, so the key never becomes an argv entry visible in the process list.
        keyCheckProc.command = ["bash", "-c",
            `bash <<'EOP_KEYCHECK'\nexport ${root.apiKeyEnvVarName}='${CF.StringUtils.shellSingleQuoteEscape(key)}'\n${script}\nEOP_KEYCHECK\n`];
        root._setKeyCheck(providerId, "checking", "");
        keyCheckProc.running = true;
    }

    Process {
        id: keyCheckProc
        property string provider: ""
        property string buffer: ""
        stdout: StdioCollector {
            onStreamFinished: keyCheckProc.buffer = text.trim()
        }
        onExited: (exitCode) => {
            const code = parseInt(keyCheckProc.buffer, 10);
            if (exitCode !== 0 || isNaN(code) || code === 0) {
                root._setKeyCheck(keyCheckProc.provider, "error", Translation.tr("Could not reach the provider"));
            } else if (code === 200) {
                root._setKeyCheck(keyCheckProc.provider, "ok", "");
            } else if (code === 401 || code === 403) {
                root._setKeyCheck(keyCheckProc.provider, "badkey", Translation.tr("The provider rejected this key"));
            } else if (code === 429) {
                root._setKeyCheck(keyCheckProc.provider, "error", Translation.tr("Rate limited — the key looks valid but is throttled"));
            } else {
                root._setKeyCheck(keyCheckProc.provider, "error", Translation.tr("Provider answered HTTP %1").arg(code));
            }
        }
    }

    // ---- first run ---------------------------------------------------------

    // No key for anything, so nothing can answer yet. Drives the setup wizard.
    readonly property bool needsSetup: {
        if (!root.apiKeysLoaded) return false;
        for (let i = 0; i < root.keyProviders.length; i++) {
            if ((root.apiKeys[root.keyProviders[i].id] ?? "").length > 0) return false;
        }
        return true;
    }

    /**
     * Write the open conversation to a Markdown file in Downloads. Hidden
     * messages (function calls and their output) are left out — the point is a
     * readable transcript, not a replayable log.
     */
    /**
     * Hide a finished turn that has nothing in it.
     *
     * A tool-call turn's whole content is internal markers, so once they're
     * stripped there is no text, no reasoning and no command left to draw — just
     * an author line and a hover toolbar attached to nothing.
     *
     * Decided here, once, rather than in the delegate: a delegate that hides
     * itself is still an item in the list, and a zero-height item still takes
     * part in the scroll arithmetic, which parked the view above the first real
     * message. Filtering on message content in the list's model instead would
     * re-run over every message on every streamed token.
     */
    function hideIfEmpty(message: AiMessageData) {
        if (!message || !message.visibleToUser) return;
        if ((message.content ?? "").length > 0) return;
        if ((message.reasoning ?? "").length > 0) return;
        if ((message.dividerText ?? "").length > 0) return;
        if ((message.commandState ?? "").length > 0) return;
        if ((message.localFilePath ?? "").length > 0) return;
        if ((message.askQuestions?.length ?? 0) > 0) return;
        if ((message.toolCalls?.length ?? 0) > 0) return;
        // Search and fetch chips are the whole visible content of this message.
        //
        // A model that decides to search emits a bare functionCall and no text,
        // so the turn carrying it has empty content by every other test here and
        // was hidden — taking the chip with it. That is why a search never
        // showed anything: the chip was being created correctly and then thrown
        // away one call later, leaving only the pause while the lookup ran.
        if ((message.searchQueries?.length ?? 0) > 0) return;
        message.visibleToUser = false;
    }

    function exportChat() {
        const lines = [];
        const title = root.currentChatDisplayTitle();
        lines.push(`# ${title}`, "");
        for (let i = 0; i < root.messageIDs.length; i++) {
            const message = root.messageByID[root.messageIDs[i]];
            if (!message || !message.visibleToUser) continue;
            if ((message.dividerText ?? "").length > 0) {
                lines.push(`---`, "", `*${message.dividerText}*`, "");
                continue;
            }
            const body = (message.content ?? "").trim();
            const command = (message.commandText ?? "").trim();
            if (body.length === 0 && command.length === 0) continue;

            const who = message.role === "user" ? (SystemInfo.username || "You")
                : message.role === "assistant" ? (root.models[message.model]?.name ?? message.model ?? "Assistant")
                : "Interface";
            lines.push(`## ${who}`, "");
            if ((message.reasoning ?? "").length > 0) {
                lines.push("<details><summary>Reasoning</summary>", "", message.reasoning, "", "</details>", "");
            }
            if (body.length > 0) lines.push(body, "");
            if (command.length > 0) {
                lines.push("```bash", `$ ${command}`, "```", "");
                if ((message.commandOutput ?? "").length > 0) {
                    lines.push("```", message.commandOutput, "```", "");
                }
            }
        }

        const safeTitle = title.replace(/[^\p{L}\p{N} _-]/gu, "").trim().replace(/\s+/g, "-").slice(0, 60) || "chat";
        const dir = CF.FileUtils.trimFileProtocol(Directories.downloads);
        const target = `${dir}/${safeTitle}.md`;
        chatExportProc.target = target;
        chatExportProc.command = ["bash", "-c",
            `printf '%s' '${CF.StringUtils.shellSingleQuoteEscape(lines.join("\n"))}' > '${CF.StringUtils.shellSingleQuoteEscape(target)}'`];
        chatExportProc.running = true;
    }

    Process {
        id: chatExportProc
        property string target: ""
        onExited: (exitCode) => {
            if (exitCode === 0) {
                Quickshell.execDetached(["notify-send", Translation.tr("Chat exported"),
                    Translation.tr("Saved to %1").arg(chatExportProc.target), "-a", "Shell"]);
            } else {
                root.addMessage(Translation.tr("Could not export the chat (exit %1)").arg(exitCode), root.interfaceRole);
            }
        }
    }

    function printTemperature() {
        root.addMessage(Translation.tr("Temperature: %1").arg(root.temperature), Ai.interfaceRole);
    }


    /**
     * Start a new chat. The current one is already on disk (autosave), so this is
     * just "put it away and open a blank one" — nothing is overwritten and nothing
     * rotates out, unlike the old five-slot ring buffer this replaces.
     */
    function newChat() {
        root.persistCurrentChat();
        // Capture the transcript before clearing; the idle summary timer may not
        // have fired yet and the memory of this chat would be lost.
        const summaryTarget = root.currentChatId;
        let transcript = "";
        for (let i = 0; i < root.messageIDs.length; i++) {
            const msg = root.messageByID[root.messageIDs[i]];
            if (!msg || msg.role === root.interfaceRole) continue;
            const role = msg.role === "user" ? "User" : "Assistant";
            transcript += `${role}: ${msg.rawContent}\n`;
        }
        memorySummaryTimer.stop();
        root.clearMessages();
        root.currentChatId = "";
        root.currentChatTitle = "";
        root.currentChatCreatedAt = 0;
        root.currentChatDraft = "";
        root.titleGenerated = false;
        if (summaryTarget.length > 0 && transcript.length > 50) {
            root.generateMemorySummary(`chat_${summaryTarget}`, transcript);
        } else {
            root.loadRecentChatSummaries();
        }
        root.chatOpened("");
    }

    function resetSessionState() {
        // Anything still queued belongs to the conversation being cleared
        root.clearQueue();
        // Destroy any live message objects to avoid leaking QML instances
        for (let i = 0; i < root.messageIDs.length; i++) {
            const msg = root.messageByID[root.messageIDs[i]];
            if (msg && msg.destroy) msg.destroy();
        }
        root.messageIDs = [];
        root.messageByID = ({});
        root.sessionSummary = "";
        root.sessionCost = 0;
        root.tokenCount.input = -1;
        root.tokenCount.output = -1;
        root.tokenCount.total = -1;
        root.generationStartTime = 0;
        root.generationSpeed = 0;
        root.condensing = false;
        // The Claude Code CLI session belongs to the conversation being discarded
        root.apiStrategies["claude-code"]?.clearSession();
        root.responseFinished();
    }

    function clearMessages() {
        root.resetSessionState();
    }

    // Soft compaction. Crossing the threshold only arms a flag: the model
    // may be mid-task, and cutting its history under it would be exactly the
    // wrong moment. The next user request compacts first — with a notice in
    // the chat — and then goes out over the condensed history.
    //
    // Thresholds by model class: Google's free tiers get a flat 128k (their
    // windows are huge and the rate limits, not the window, are the wall);
    // local models and paid keys spend 60% of their own window first.
    property bool pendingCompaction: false
    // Runs after a compaction's summary has landed and the history has been
    // cut — the deferred request that armed the compaction re-enters here.
    property var postCompactHook: null
    function maybeCompactHistory() {
        if (root.condensing || root.isGenerating) return;
        const model = models[currentModelId];
        const threshold = model?.api_format === "gemini"
            ? 131072
            : Math.floor(root.contextWindowTokens * 0.6);
        const used = root.tokenCount.total > 0 ? root.tokenCount.total : estimateChatTokens();
        if (used < threshold) return;
        if (root.messageIDs.length <= 6) return; // keep enough live turns to hold a conversation
        root.pendingCompaction = true;
    }

    function runPendingCompaction() {
        root.pendingCompaction = false;
        const keepCount = 6;
        const compressCount = root.messageIDs.length - keepCount;
        if (compressCount < 3) return;
        let transcript = "";
        if (root.sessionSummary.length > 0) {
            transcript += `Existing Context Summary: ${root.sessionSummary}\n\n`;
        }
        transcript += "Recent interaction to be compressed:\n";
        for (let i = 0; i < compressCount; i++) {
            const msg = root.messageByID[root.messageIDs[i]];
            if (!msg || msg.role === root.interfaceRole) continue;
            const role = msg.role === "user" ? "User" : "Assistant";
            transcript += `${role}: ${msg.rawContent}\n`;
        }
        root.addMessage(Translation.tr("Compacting the conversation history — one moment."), root.interfaceRole);
        root.postCompactHook = () => requester.makeRequest(false);
        root.performSemanticSummary(transcript, compressCount);
    }

    // Approximate token count for a string (~4 chars per token)
    function estimateTokens(text) {
        return Math.ceil((text?.length ?? 0) / 4);
    }

    // Get total estimated tokens in the current chat
    function estimateChatTokens() {
        let total = estimateTokens(root.systemPrompt);
        for (let i = 0; i < root.messageIDs.length; i++) {
            const msg = root.messageByID[root.messageIDs[i]];
            if (msg) total += estimateTokens(msg.rawContent);
        }
        return total;
    }

    function trimContextIfNeeded(maxTokens) {
        if (maxTokens <= 0) return;
        if (estimateChatTokens() <= maxTokens) return;
        if (root.messageIDs.length <= 6) return; // need enough messages to compress

        // Collect oldest messages to compress (keep last 4 messages intact)
        const keepCount = 4;
        const compressCount = root.messageIDs.length - keepCount;
        if (compressCount < 3) return;

        let transcript = "";
        if (root.sessionSummary.length > 0) {
            transcript += `Existing Context Summary: ${root.sessionSummary}\n\n`;
        }
        transcript += "Recent interaction to be compressed:\n";
        for (let i = 0; i < compressCount; i++) {
            const msg = root.messageByID[root.messageIDs[i]];
            if (!msg || msg.role === root.interfaceRole) continue;
            const role = msg.role === "user" ? "User" : "Assistant";
            transcript += `${role}: ${msg.rawContent}\n`;
        }

        root.performSemanticSummary(transcript, compressCount);
    }

    function performSemanticSummary(transcript, countToRemove) {
        // Don't stack summarizer requests — wait for the in-flight one to finish
        if (summarizerProc.running || root.condensing) return;
        const model = models[root.summarizerModelId];
        if (!model) {
            console.log("[AI] Summarizer model not found");
            return;
        }

        const prompt = "You are a conversation summarizer. Condense the provided conversation history into a very tight summary (approx 3-4 lines). " +
                       "Preserve essential context, technical facts, and the user's ultimate goal. If an existing summary is provided, " +
                       "merge the new information into it to maintain a single continuous summary of the session. " +
                       "Output ONLY the plain text summary, no preamble.";

        const summarizerData = geminiStrategy.buildRequestData(model, [{ role: "user", rawContent: transcript }], prompt, 0.3, [], "", false, 0);
        
        // Non-streaming request via summarizerProc (batch generateContent)
        const endpoint = geminiStrategy.buildEndpoint(model).replace(":streamGenerateContent", ":generateContent");
        const apiKey = root.apiKeys ? (root.apiKeys[model.key_id] ?? "") : "";
        
        // SECURITY HARDENING: Use in-memory bash heredoc for summarizer to protect API keys.
        const curlCmd = `curl -s "${endpoint}" -H "Content-Type: application/json" --data '${CF.StringUtils.shellSingleQuoteEscape(JSON.stringify(summarizerData))}'`;
        const escapedApiKey = CF.StringUtils.shellSingleQuoteEscape(apiKey);
        const bashCommand = `bash <<'EOP_SUMMARIZER'\nexport ${root.apiKeyEnvVarName}='${escapedApiKey}'\n${curlCmd}\nEOP_SUMMARIZER\n`;
        
        root.condensing = true;
        summarizerProc.countToRemove = countToRemove;
        summarizerProc.command = ["bash", "-c", bashCommand];
        summarizerProc.running = true;
    }

    Process {
        id: summarizerProc
        property int countToRemove: 0
        property string buffer: ""
        stdout: SplitParser {
            onRead: data => { summarizerProc.buffer += data; }
        }
        onExited: (exitCode, exitStatus) => {
            root.condensing = false;
            if (exitCode === 0) {
                try {
                    const response = JSON.parse(summarizerProc.buffer);
                    // A blocked or empty candidate has no parts at all.
                    const newSummary = response.candidates?.[0]?.content?.parts?.[0]?.text;
                    if (newSummary && newSummary.length > 0) {
                        root.sessionSummary = newSummary.trim();
                        console.log("[AI] Context compressed. New summary length:", root.sessionSummary.length);
                        const removed = summarizerProc.countToRemove;
                        // Safely remove messages in bulk (this also saves the chat)
                        root.removeMessagesRange(0, removed);
                        // Say so. Compaction used to delete the top of the
                        // conversation silently, which reads as messages going missing.
                        root.addDivider(
                            Translation.tr("Context compacted — %1 earlier messages summarised").arg(removed),
                            "compress", true);
                    }
                } catch (e) { console.log("[AI] Summarizer parse error:", e); }
                // Whatever the summary did, the request that armed the
                // compaction is still owed its turn.
                if (root.postCompactHook) {
                    const hook = root.postCompactHook;
                    root.postCompactHook = null;
                    hook();
                }
            }
            summarizerProc.buffer = "";
        }
    }

    // Pull the memory summaries of the few most recently touched chats, so a new
    // conversation starts knowing roughly what the last ones were about.
    property int recentSummaryCount: 5

    // ---- recall ------------------------------------------------------------

    /**
     * Past-chat summaries that look related to the question being asked.
     *
     * Word overlap, not embeddings: an embedding index would mean an API call
     * per chat to build and another per question to search, which is the bill
     * this is trying to avoid. Overlap is free, runs on a handful of one-line
     * summaries, and is right often enough that being wrong costs nothing —
     * nothing is injected at all.
     */
    function recallForQuestion(question) {
        const text = (question ?? "").toLowerCase();
        if (text.length < 8) return "";

        // Words worth matching on: short ones are grammar in every language.
        // Matched on a stem rather than whole: "наушниках" and "наушники" are the
        // same word, and a question is almost never phrased in the case the
        // summary happened to use. Trimming the tail is crude, needs no
        // dictionary, and errs towards matching — which costs nothing, because a
        // wrong match adds one line and a missed one adds nothing at all.
        // Split on punctuation and space rather than on "not a letter": QML's
        // engine doesn't honour \p{L}, and a negated ASCII class would treat every
        // Cyrillic character as a separator and leave nothing to match on.
        const stems = text.split(/[\s,.;:!?()\[\]{}"'`«»<>@#$%^&*+=~|\\\/—–-]+/)
            .filter(w => w.length >= 4)
            .map(w => w.slice(0, Math.max(4, Math.ceil(w.length * 0.7))));
        if (stems.length === 0) return "";

        const scored = [];
        for (let i = 0; i < root.chatSummaries.length; i++) {
            const entry = root.chatSummaries[i];
            if (entry.id === root.currentChatId) continue;
            const haystack = entry.text.toLowerCase();
            const hit = {};
            for (let j = 0; j < stems.length; j++) {
                if (haystack.indexOf(stems[j]) !== -1) hit[stems[j]] = true;
            }
            const score = Object.keys(hit).length;
            if (score >= 2) scored.push({ score: score, text: entry.text });
        }
        if (scored.length === 0) return "";

        scored.sort((a, b) => b.score - a.score);
        return scored.slice(0, 2).map(e => `- ${e.text}`).join("\n");
    }

    // [{ id, text }] for every chat that has a summary — the corpus recall
    // searches. Loaded once at startup and refreshed when a summary is written,
    // so a question costs no disk reads.
    property var chatSummaries: []

    /**
     * Read every chat's summary into the recall corpus.
     *
     * Reads them all rather than the five most recent: the whole point of
     * matching is that the relevant conversation may be old, and a one-line
     * summary per chat is small enough to hold in memory. Nothing is sent
     * anywhere until a question actually matches one.
     */
    function loadRecentChatSummaries() {
        try {
            const corpus = [];
            const all = chatStore.index ?? [];
            for (let i = 0; i < all.length; i++) {
                try {
                    chatSummaryLoader.path = "";
                    chatSummaryLoader.path = `${Directories.aiChats}/chat_${all[i].id}.summary.txt`;
                    const content = chatSummaryLoader.text();
                    if (content && content.trim().length > 5) {
                        corpus.push({ "id": all[i].id, "text": content.trim() });
                    } else if ((all[i].title ?? "").length > 0 || (all[i].preview ?? "").length > 0) {
                        // No generated summary yet — the title and opening question
                        // are still something to match against.
                        corpus.push({
                            "id": all[i].id,
                            "text": `${all[i].title || ""} ${all[i].preview || ""}`.trim()
                        });
                    }
                } catch (e) {
                    continue;
                }
            }
            root.chatSummaries = corpus;
        } catch (e) {
            console.log("[AI] Could not load chat summaries:", e);
        }
    }

    Process {
        id: backgroundMemoryProc
        property string chatName: ""
        property string buffer: ""
        stdout: SplitParser {
            onRead: data => { backgroundMemoryProc.buffer += data; }
        }
        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0) {
                try {
                    const response = JSON.parse(backgroundMemoryProc.buffer);
                    // A blocked or empty candidate has no parts at all, and this
                    // runs in the background where a thrown error is just log noise.
                    const newSummary = response.candidates?.[0]?.content?.parts?.[0]?.text;
                    if (newSummary && newSummary.length > 0) {
                        const fileContent = CF.StringUtils.shellSingleQuoteEscape(newSummary.trim());
                        const safeChatName = CF.StringUtils.shellSingleQuoteEscape(backgroundMemoryProc.chatName);
                        const safeDir = CF.StringUtils.shellSingleQuoteEscape(String(Directories.aiChats).replace(/^file:\/\//, ""));
                        saveSummaryProc.command = ["bash", "-c", `printf '%s' '${fileContent}' > '${safeDir}'/'${safeChatName}'.summary.txt`];
                        saveSummaryProc.running = true;
                    }
                } catch (e) { console.log("[AI] Memory Summarizer parse error:", e); }
            }
            backgroundMemoryProc.buffer = "";
            backgroundMemoryProc.chatName = "";
        }
    }

    Process {
        id: saveSummaryProc
        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0) root.loadRecentChatSummaries();
        }
    }

    function generateMemorySummary(chatName, transcript) {
        if (backgroundMemoryProc.running) return;
        const model = models[root.summarizerModelId];
        if (!model) return;
        const prompt = "You are a memory module. Summarize the following chat into a very brief, concise bullet point detailing the context, key decisions, and user's intent. Output ONLY the short summary in the same language as the chat, so it can be injected into the next chat session's memory.";
        const requestData = geminiStrategy.buildRequestData(model, [{ role: "user", rawContent: transcript }], prompt, 0.3, [], "", false, 0);
        
        const endpoint = geminiStrategy.buildEndpoint(model).replace(":streamGenerateContent", ":generateContent");
        const apiKey = root.apiKeys ? (root.apiKeys[model.key_id] ?? "") : "";
        if (!apiKey) return;
        
        const curlCmd = `curl -s "${endpoint}" -H "Content-Type: application/json" --data '${CF.StringUtils.shellSingleQuoteEscape(JSON.stringify(requestData))}'`;
        const escapedApiKey = CF.StringUtils.shellSingleQuoteEscape(apiKey);
        const bashCommand = `bash <<'EOP_MEMORY'\nexport ${root.apiKeyEnvVarName}='${escapedApiKey}'\n${curlCmd}\nEOP_MEMORY\n`;
        
        backgroundMemoryProc.chatName = chatName;
        backgroundMemoryProc.command = ["bash", "-c", bashCommand];
        backgroundMemoryProc.running = true;
    }

    // ---- automatic chat titles ---------------------------------------------

    property bool titleGenerated: false

    /**
     * Name the chat from its opening exchange, once, using the cheap model. Falls
     * back to a trimmed version of the first question when there's no API key for
     * the summarizer — an untitled chat in the list is worse than a crude title.
     */
    function maybeGenerateTitle() {
        if (root.titleGenerated || root.currentChatId.length === 0) return;
        if (root.messageIDs.length < 2) return;

        let firstUser = "";
        let firstAssistant = "";
        for (let i = 0; i < root.messageIDs.length; i++) {
            const msg = root.messageByID[root.messageIDs[i]];
            if (!msg || msg.role === root.interfaceRole) continue;
            if (!firstUser && msg.role === "user") firstUser = msg.rawContent;
            else if (firstUser && !firstAssistant && msg.role === "assistant") firstAssistant = msg.rawContent;
        }
        if (firstUser.length === 0 || firstAssistant.length === 0) return;

        root.titleGenerated = true; // One attempt per chat, success or not
        root.currentChatTitle = root.fallbackTitle(firstUser);

        const model = models[root.summarizerModelId];
        const apiKey = model ? (root.apiKeys?.[model.key_id] ?? "") : "";
        if (!model || !apiKey || titleProc.running) {
            root.persistCurrentChat();
            return;
        }

        const prompt = "Write a title for this conversation: at most 5 words, no quotes, no trailing period, "
            + "in the same language the user is writing in. Output only the title.";
        const transcript = `User: ${firstUser.substring(0, 800)}\nAssistant: ${firstAssistant.substring(0, 400)}`;
        const requestData = geminiStrategy.buildRequestData(model, [{ role: "user", rawContent: transcript }], prompt, 0.3, [], "", false, 0);
        const endpoint = geminiStrategy.buildEndpoint(model).replace(":streamGenerateContent", ":generateContent");
        const curlCmd = `curl -s "${endpoint}" -H "Content-Type: application/json" --data '${CF.StringUtils.shellSingleQuoteEscape(JSON.stringify(requestData))}'`;
        const escapedApiKey = CF.StringUtils.shellSingleQuoteEscape(apiKey);

        titleProc.targetChatId = root.currentChatId;
        titleProc.buffer = "";
        titleProc.command = ["bash", "-c", `bash <<'EOP_TITLE'\nexport ${root.apiKeyEnvVarName}='${escapedApiKey}'\n${curlCmd}\nEOP_TITLE\n`];
        titleProc.running = true;
    }

    function fallbackTitle(text) {
        const clean = (text ?? "").replace(/\s+/g, " ").trim();
        if (clean.length === 0) return "";
        return clean.length > 40 ? clean.slice(0, 40).trim() + "…" : clean;
    }

    Process {
        id: titleProc
        property string targetChatId: ""
        property string buffer: ""
        stdout: SplitParser {
            onRead: data => { titleProc.buffer += data; }
        }
        onExited: exitCode => {
            const raw = titleProc.buffer;
            titleProc.buffer = "";
            if (exitCode !== 0 || !titleProc.targetChatId) return;
            let title = "";
            try {
                title = JSON.parse(raw).candidates?.[0]?.content?.parts?.[0]?.text ?? "";
            } catch (e) {
                return;
            }
            title = title.replace(/^["'`\s]+|["'`\s.]+$/g, "").split("\n")[0];
            if (title.length === 0 || title.length > 80) return;
            // The user may have moved on to another chat while this was in flight.
            root.renameChat(titleProc.targetChatId, title);
        }
    }

    Timer {
        id: memorySummaryTimer
        interval: 10000 // 10s idle
        onTriggered: {
            if (root.messageIDs.length < 2) return;
            let transcript = "";
            for (let i = 0; i < root.messageIDs.length; i++) {
                const msg = root.messageByID[root.messageIDs[i]];
                if (!msg || msg.role === root.interfaceRole) continue;
                const role = msg.role === "user" ? "User" : "Assistant";
                transcript += `${role}: ${msg.rawContent}\n`;
            }
            if (transcript.length > 50 && root.currentChatId.length > 0) {
                root.generateMemorySummary(`chat_${root.currentChatId}`, transcript);
            }
        }
    }

    FileView {
        id: chatSummaryLoader
        watchChanges: false
        blockLoading: true
        // A chat that hasn't been summarised yet simply has no summary file, and
        // loadRecentChatSummaries already falls back to its title and opening
        // line. Absence is the normal case here, not an error worth a line per
        // chat every time the corpus is rebuilt.
        printErrors: false
    }



    Process {
        id: requester
        stdinEnabled: true
        onRunningChanged: {
            if (!requester.running || requester.pendingScript.length === 0) return;
            requester.write(requester.pendingScript);
            requester.pendingScript = "";
            // Closing stdin is what tells bash the script has ended and to run it.
            requester.stdinEnabled = false;
        }
        property list<string> baseCommand: ["bash", "-c"]
        property AiMessageData message
        property int retryCount: 0
        readonly property int maxRetries: 3
        property bool retryPending: false
        // Set when handleFunctionCall wants to dispatch the follow-up turn but the
        // streaming process hasn't exited yet — drained in onExited.
        property bool dispatchAfterExit: false
        // Earlier answers handed over by regenerateById, attached to the message
        // this request is about to create.
        property var pendingVariants: []
        // Written to the process's stdin once it's up; see makeRequest.
        property string pendingScript: ""
        property ApiStrategy currentStrategy

        function markDone() {
            // Idempotent — strategies sometimes emit `finished:true` twice (e.g. Anthropic's
            // message_delta then message_stop), and we don't want to double-charge cost.
            if (requester.message?.done) return;
            requester.message.done = true;
            // Close the reasoning clock for responses that end without ever emitting
            // text after the thoughts (tool-only turns, aborted streams).
            if (requester.message.reasoningStartTime > 0 && requester.message.reasoningEndTime === 0) {
                requester.message.reasoningEndTime = Date.now();
            }
            // Reset adaptive flush interval for next message
            streamFlushTimer.interval = 50;
            // If content was truncated for large response, now show full content.
            // Route it back through the flusher rather than assigning rawContent
            // directly — that path also strips internal markers and <think> tags.
            if (requester.message.content !== requester.message.rawContent) {
                streamFlushTimer.flushNow();
            }
            root.hideIfEmpty(requester.message);
            // Calculate generation speed
            if (root.generationStartTime > 0 && root.tokenCount.output > 0) {
                const elapsed = (Date.now() - root.generationStartTime) / 1000;
                root.generationSpeed = elapsed > 0 ? Math.round(root.tokenCount.output / elapsed * 10) / 10 : 0;
            }
            // Calculate session cost
            if (root.tokenCount.input > 0) {
                root.sessionCost += root.calculateCost(root.currentModelId, root.tokenCount.input, root.tokenCount.output, root.tokenCount.cacheRead, root.tokenCount.cacheWrite);
            }
            if (root.postResponseHook) {
                root.postResponseHook();
                root.postResponseHook = null;
            }
            root.persistCurrentChat()
            root.refreshGeminiHeadCache()
            root.maybeCompactHistory()
            memorySummaryTimer.restart()
            root.responseFinished()
        }

        function makeRequest(retry = false) {
            // Defer until the current streaming process exits — otherwise we'd reassign
            // requester.message mid-stream and the trailing `finished:true` chunk would
            // close the wrong (newly-created) message.
            if (requester.running && !retry) {
                requester.dispatchAfterExit = true;
                return;
            }
            // Soft compaction fires here: the armed flag from the finished turn
            // condenses the history before this request goes out, and the hook
            // re-enters makeRequest once the summary has landed.
            if (root.pendingCompaction && !retry && !root.condensing) {
                root.runPendingCompaction();
                return;
            }

            // Free-tier pacing: a first-time request waits out the adaptive gap
            // since the previous start. Retries are exempt — a 429 retry already
            // waits what the server demanded, which dwarfs this.
            const sinceLastStart = Date.now() - root.lastRequestStartMs;
            const paceWait = root.minRequestIntervalMs - sinceLastStart;
            if (paceWait > 0 && !retry) {
                pacingTimer.pendingRetry = retry;
                pacingTimer.interval = paceWait;
                pacingTimer.start();
                return;
            }
            root.noteRequestStart();
            if (!retry) requester.retryCount = 0;
            requester.retryPending = false;
            requester.dispatchAfterExit = false;
            // A fresh request clears any prior abort state
            root.aborted = false;
            // Start generation timer
            root.generationStartTime = Date.now();
            root.generationSpeed = 0;

            const model = models[currentModelId];
            if (!model) {
                root.addMessage(Translation.tr("No model selected or model not found. Use /model to pick one."), root.interfaceRole);
                return;
            }

            // Fetch API keys if needed
            if (model.requires_key && !KeyringStorage.loaded) KeyringStorage.fetchKeyringData();
            
            requester.currentStrategy = root.currentApiStrategy;
            requester.currentStrategy.reset(); // Reset strategy state

            /* Put API key in environment variable */
            if (model.requires_key) requester.environment[`${root.apiKeyEnvVarName}`] = root.apiKeys ? (root.apiKeys[model.key_id] ?? "") : ""

            // Context compaction moved to markDone: the server's own token
            // count for the finished turn is the honest measure, and a fixed
            // 32k threshold compacted a million-token window at three percent
            // full, summarizing away history nobody needed to lose.

            /* Build endpoint, request data */
            const endpoint = root.currentApiStrategy.buildEndpoint(model);
            const messageArray = root.messageIDs.map(id => root.messageByID[id]);
            // Filter out null entries and interface messages
            let filteredMessageArray = messageArray.filter(message => message != null && message.role !== Ai.interfaceRole);

            // Inject session summary at the beginning if present
            if (root.sessionSummary.length > 0) {
                const summaryMsg = root.aiMessageComponent.createObject(root, {
                    "role": "user",
                    "rawContent": `[IMPORTANT CONTEXT SUMMARY OF PREVIOUS CONVERSATION PART: ${root.sessionSummary}]`,
                    "visibleToUser": false,
                    "done": true
                });
                filteredMessageArray.unshift(summaryMsg);
            }

            // Time, focused window and any recalled conversation ride on a copy of
            // the newest user turn rather than in the system prompt. The prefix
            // stays byte-identical between turns, which is the only way prompt
            // caching ever hits; this block is a few dozen tokens and is supposed
            // to change.
            for (let i = filteredMessageArray.length - 1; i >= 0; i--) {
                const original = filteredMessageArray[i];
                if (original.role !== "user" || (original.functionName ?? "").length > 0) continue;
                const context = root.volatileContext(original.rawContent);
                const augmented = root.aiMessageComponent.createObject(root, {
                    "role": "user",
                    "rawContent": `${original.rawContent}\n\n${context}`,
                    "fileMimeType": original.fileMimeType,
                    "fileUri": original.fileUri,
                    "fileBase64": original.fileBase64,
                    "fileTextContent": original.fileTextContent,
                    "localFilePath": original.localFilePath,
                    "visibleToUser": false,
                    "done": true
                });
                filteredMessageArray[i] = augmented;
                break;
            }

            const toolsForFormat = root.tools[model.api_format] ?? root.tools["openai"];
            const toolSet = root.withMcpTools(toolsForFormat[root.currentTool] ?? [], model.api_format);
            const promptForStrategy = root.currentApiStrategy.bringsOwnTools
                ? root.personaPrompt : root.systemPrompt;
            const data = root.currentApiStrategy.buildRequestData(model, filteredMessageArray, promptForStrategy, root.temperature, toolSet, root.pendingFilePath);
            // console.log("[Ai] Request data: ", JSON.stringify(data, null, 2));

            let requestHeaders = {
                "Content-Type": "application/json",
            }
            
            /* Create local message object */
            if (!retry) {
                requester.message = root.aiMessageComponent.createObject(root, {
                    "role": "assistant",
                    "model": currentModelId,
                    "content": "",
                    "rawContent": "",
                    "done": false,
                    "variants": requester.pendingVariants ?? [],
                    "variantIndex": 0,
                });
                requester.pendingVariants = [];
                const id = idForMessage(requester.message);
                // map-first so the delegate's `Ai.messageByID[id]` binding is non-null
                // the instant the ScriptModel sees the new id (mutating a `var`'s
                // sub-property doesn't fire QML's property-change signal).
                root.messageByID[id] = requester.message;
                root.messageIDs = [...root.messageIDs, id];
            } else {
                requester.message.rawContent = "";
                requester.message.content = "";
                requester.message.done = false;
            }

            /* Build header string for curl */ 
            let headerString = Object.entries(requestHeaders)
                .filter(([k, v]) => v && v.length > 0)
                .map(([k, v]) => `-H '${k}: ${v}'`)
                .join(' ');

            // console.log("Request headers: ", JSON.stringify(requestHeaders));
            // console.log("Header string: ", headerString);

            /* Get authorization header from strategy */
            const authHeader = requester.currentStrategy.buildAuthorizationHeader(root.apiKeyEnvVarName);
            
            /* Script shebang */
            const scriptShebang = "#!/usr/bin/env bash\n";

            /* Create command string */
            //
            // The payload goes in on stdin, not as an argument. Linux caps a
            // single argv entry at 128KB regardless of how much room the whole
            // argument list has, so `--data '<json>'` died with E2BIG — exit 126,
            // reported as a connection error — the moment a conversation or an
            // attached image pushed the JSON past that. A screenshot is a few
            // hundred KB base64, so every one of them failed.
            //
            // The heredoc is quoted, so nothing inside it is expanded: the
            // payload is data and is treated as data.
            const payloadHeredoc = "EOP_AI_PAYLOAD";
            const payload = JSON.stringify(data).split(payloadHeredoc).join("EOP_AI_PAYLOAD_");
            let scriptRequestContent = ""
            scriptRequestContent += `curl --no-buffer "${endpoint}"`
                + ` ${headerString}`
                + (authHeader ? ` ${authHeader}` : "")
                + ` --data @- <<'${payloadHeredoc}'\n`
                + payload + "\n"
                + payloadHeredoc + "\n"

            /* Send the request */
            const scriptContent = requester.currentStrategy.finalizeScriptContent(scriptShebang + scriptRequestContent)
            
            // The script goes to bash on stdin, not as an argument.
            //
            // Nothing sensitive touches disk either way — that was the point of the
            // heredoc — but a heredoc inside `bash -c "<script>"` is still one argv
            // entry, and Linux caps a single entry at 128KB. Moving the payload off
            // curl's argv wasn't enough: the payload is *inside* the script, so an
            // attached photo blew the same limit one level up. The process then
            // failed to exec with no exit code to report, which is why it sat on
            // the typing dots forever with nothing in the log.
            requester.pendingScript = scriptContent;
            requester.command = ["bash", "-s"];
            // Closed at the end of the previous request (that's what told bash to
            // stop reading and run). Every request after the first one needs this
            // set back to true, or the new process starts with stdin already
            // disabled — the script never gets written, and bash just sits there
            // forever with nothing to run and no way to signal it never will.
            requester.stdinEnabled = true;
            requester.running = true
        }

        stdout: SplitParser {
            onRead: data => {
                if (data.length === 0) return;

                try {
                    const result = requester.currentStrategy.parseResponseLine(data, requester.message);

                    if ((result.errorCode === 503 || result.errorCode === 429) && requester.retryCount < requester.maxRetries) {
                        requester.retryCount++;
                        requester.retryPending = true;
                        if (result.errorCode === 429) {
                            // The model said "too fast": widen the send gap so
                            // the follow-up turns slow down with it, and wait
                            // exactly what the server asked for.
                            root.noteRateLimitHit();
                            const waitSecs = Math.max(result.retryDelay ?? 0, 2);
                            requester.message.content = Translation.tr("*[Rate limited by Google. Waiting %1s... (%2/%3)]*").arg(Math.round(waitSecs)).arg(requester.retryCount).arg(requester.maxRetries);
                            retryTimer.interval = 1000 * waitSecs;
                        } else {
                            requester.message.content = Translation.tr("*[High demand. Retrying... (%1/%2)]*").arg(requester.retryCount).arg(requester.maxRetries);
                            retryTimer.interval = 1000 * Math.pow(2, requester.retryCount - 1);
                        }
                        retryTimer.start();
                        return;
                    }
                    if (result.errorCode === 429) {
                        // Retries are gone. Say so where the answer would have
                        // been — a silent empty bubble reads as a hang.
                        requester.message.rawContent = Translation.tr("**Rate limited by Google** and retries ran out. Wait a minute and send it again — the sidebar will pace itself.");
                        requester.message.content = requester.message.rawContent;
                        requester.markDone();
                        return;
                    }

                    if (result.tokenUsage) {
                        root.tokenCount.input = result.tokenUsage.input;
                        root.tokenCount.output = result.tokenUsage.output;
                        root.tokenCount.total = result.tokenUsage.total;
                        root.tokenCount.cacheRead = result.tokenUsage.cacheRead ?? 0;
                        root.tokenCount.cacheWrite = result.tokenUsage.cacheWrite ?? 0;
                        root.tokenCount.reasoningTokens = result.tokenUsage.reasoningTokens ?? 0;
                        if (result.tokenUsage.total > 0) root.noteRequestOk();
                    }
                    if (result.functionCall) {
                        // Flush content immediately before function call
                        streamFlushTimer.flushNow();
                        const callOwner = requester.message;
                        callOwner.functionCall = result.functionCall;
                        // The function call ends THIS turn — close it before dispatching, even if
                        // the strategy also reports finished:true (which would otherwise close
                        // the freshly-created next message instead).
                        if (result.finished) {
                            requester.markDone();
                        }
                        root.handleFunctionCall(result.functionCall.name, result.functionCall.args, callOwner);
                    } else if (result.finished) {
                        streamFlushTimer.flushNow();
                        requester.markDone();
                    } else {
                        // Schedule debounced content flush
                        streamFlushTimer.restart();
                    }
                    
                } catch (e) {
                    console.log("[AI] Could not parse response: ", e);
                    requester.message.rawContent += data;
                    streamFlushTimer.restart();
                }
            }
        }

        onExited: (exitCode, exitStatus) => {
            streamFlushTimer.flushNow();
            const result = requester.currentStrategy.onRequestFinished(requester.message);

            if (requester.retryPending) return;

            // Late functionCall (e.g. OpenAI tool call that didn't get a finish_reason chunk)
            if (result && result.functionCall) {
                const callOwner = requester.message;
                callOwner.functionCall = result.functionCall;
                requester.markDone();
                root.handleFunctionCall(result.functionCall.name, result.functionCall.args, callOwner);
            } else if (result && result.finished) {
                requester.markDone();
            } else if (!requester.message.done) {
                requester.markDone();
            }

            // Handle error responses
            if (requester.message.content.includes("API key not valid")) {
                root.addApiKeyAdvice(models[requester.message.model]);
            }

            // Handle curl/network errors
            if (exitCode !== 0 && requester.message.content.length === 0) {
                requester.message.content = Translation.tr("**Connection error** (exit code %1). Check your network and API key.").arg(exitCode);
                requester.message.rawContent = requester.message.content;
            }

            // Clean up fileBase64 to free memory (keep path only)
            for (let i = 0; i < root.messageIDs.length; i++) {
                const msg = root.messageByID[root.messageIDs[i]];
                if (msg && msg.fileBase64 && msg.fileBase64.length > 0 && msg.done) {
                    msg.fileBase64 = ""; // Free memory, base64 data no longer needed
                }
            }

            // Drain any deferred follow-up request (function-call tools that sync-dispatched
            // mid-stream). Skip if the user aborted in the meantime.
            if (requester.dispatchAfterExit && !root.aborted) {
                requester.dispatchAfterExit = false;
                Qt.callLater(() => requester.makeRequest());
            } else {
                requester.dispatchAfterExit = false;
            }
        }
    }

    Timer {
        id: retryTimer
        interval: 1000
        onTriggered: requester.makeRequest(true)
    }

    // Holds a fresh request back until the adaptive send gap has passed.
    Timer {
        id: pacingTimer
        property bool pendingRetry: false
        onTriggered: requester.makeRequest(pendingRetry)
    }

    // Debounced content flush: batches rapid token updates into intervals
    // This prevents re-parsing markdown on every single token
    Timer {
        id: streamFlushTimer
        interval: 50
        repeat: false

        // Thresholds for adaptive rendering
        readonly property int mediumContentThreshold: 12000  // Start mild throttling
        readonly property int largeContentThreshold: 40000   // Heavy throttling

        function flushNow() {
            streamFlushTimer.stop();
            if (!requester.message) return;
            const msg = requester.message;

            // Strip hidden internal markers from UI content
            let cleanContent = msg.rawContent.replace(/\[\[\s*(Function|Output of).*?\s*\]\]\n?/g, "").trim();

            // Fallback for models that inline <think> tags in the text rather than
            // exposing reasoning as its own stream field — local models via Ollama
            // mostly. Providers handled at the strategy layer never reach this branch
            // (no tags), and extractThinkTags bails on an indexOf miss, so it's free.
            const split = CF.StringUtils.extractThinkTags(cleanContent);
            if (split.reasoning.length > 0) {
                if (msg.reasoningStartTime === 0) msg.reasoningStartTime = Date.now();
                msg.reasoning = split.reasoning;
                cleanContent = split.content.trim();
                // The tag closed and real text follows: reasoning is over.
                if (msg.reasoningEndTime === 0 && cleanContent.length > 0) msg.reasoningEndTime = Date.now();
            }

            if (msg.content === cleanContent) return;

            const len = cleanContent.length;

            // For large responses during active streaming: throttle hard.
            if (!msg.done && len > largeContentThreshold) {
                const newInterval = Math.min(2000, 80 + Math.floor(len / 1000) * 15);
                if (streamFlushTimer.interval !== newInterval)
                    streamFlushTimer.interval = newInterval;

                const tail = cleanContent.slice(-30000);
                const notice = `> ⚠️ *Large response — showing last 30K of ${Math.round(len/1000)}K chars. Full content sent to model.*\n\n`;
                msg.content = notice + tail;
                return;
            }

            if (!msg.done && len > mediumContentThreshold) {
                const newInterval = Math.min(300, 50 + Math.floor(len / 2000) * 10);
                if (streamFlushTimer.interval !== newInterval)
                    streamFlushTimer.interval = newInterval;
            } else {
                streamFlushTimer.interval = 50;
            }

            msg.content = cleanContent;
        }

        onTriggered: flushNow()
    }

    function sendUserMessage(message) {
        if (message.length === 0 && root.pendingFilePath.length === 0) return;
        root.addMessage(message, "user");
        requester.makeRequest();
    }

    // What's been attached but not yet sent. Encoded as soon as it's picked
    // rather than while the request is being built: base64 needs a subprocess,
    // building a request doesn't get to wait for one, and the old arrangement
    // encoded the file *after* the payload had already been assembled — so the
    // picture reached the message object and never the model.
    property string pendingFileMime: ""
    property string pendingFileBase64: ""
    property string pendingFileText: ""
    readonly property bool attachmentEncoding: attachEncodeProc.running

    function attachFile(filePath: string) {
        const path = CF.FileUtils.trimFileProtocol(filePath);
        // Attaching nothing means detaching. Two callers already assumed that —
        // the ✕ on the attachment and Escape in the composer — and both silently
        // did nothing, because this used to just return and leave the file on.
        if (path.length === 0) {
            root.clearAttachment();
            return;
        }
        root.pendingFilePath = path;
        root.pendingFileMime = "";
        root.pendingFileBase64 = "";
        root.pendingFileText = "";
        attachEncodeProc.buffer = "";
        attachEncodeProc.running = false;
        attachEncodeProc.command = ["bash", "-c",
            `set -e\n`
            + `p='${CF.StringUtils.shellSingleQuoteEscape(path)}'\n`
            + `[ -r "$p" ] || { echo '{"error":"cannot read that file"}'; exit 0; }\n`
            + `m=$(file -b --mime-type "$p")\n`
            // Images, audio and video go as bytes; everything else is read as
            // text, which is what a model can actually do something with.
            + `if echo "$m" | grep -qE '^(image|audio|video)/'; then\n`
            + `  printf '{"mime":"%s","data":"%s"}\n' "$m" "$(base64 -w0 "$p")"\n`
            + `else\n`
            + `  head -c 100000 "$p" | python3 -c 'import json,sys; print(json.dumps({"mime": sys.argv[1], "text": sys.stdin.read()}))' "$m"\n`
            + `fi\n`];
        attachEncodeProc.running = true;
    }

    function clearAttachment() {
        // Stop the encode first. A big screenshot takes a moment to base64, and
        // without this, detaching mid-encode let the process finish and write
        // the bytes back over the fields we just cleared — an attachment with no
        // path, which still went out with the next message.
        attachEncodeProc.running = false;
        attachEncodeProc.buffer = "";
        root.pendingFilePath = "";
        root.pendingFileMime = "";
        root.pendingFileBase64 = "";
        root.pendingFileText = "";
    }

    Process {
        id: attachEncodeProc
        property string buffer: ""
        stdout: StdioCollector {
            onStreamFinished: attachEncodeProc.buffer = text
        }
        onExited: exitCode => {
            try {
                const parsed = JSON.parse(attachEncodeProc.buffer);
                if (parsed.error) {
                    root.addMessage(Translation.tr("Could not read that file: %1").arg(parsed.error), root.interfaceRole);
                    root.clearAttachment();
                    return;
                }
                root.pendingFileMime = parsed.mime ?? "";
                root.pendingFileBase64 = parsed.data ?? "";
                root.pendingFileText = parsed.text ?? "";
            } catch (e) {
                root.addMessage(Translation.tr("Could not read that attachment."), root.interfaceRole);
                root.clearAttachment();
            }
            attachEncodeProc.buffer = "";
        }
    }

    function snapshotOf(message: AiMessageData) {
        return {
            "content": message.content,
            "rawContent": message.rawContent,
            "reasoning": message.reasoning,
            "reasoningSeconds": message.reasoningSeconds,
            "reasoningTokens": message.reasoningTokens,
            "model": message.model,
            "timestamp": message.timestamp,
            "annotationSources": message.annotationSources,
            "searchQueries": message.searchQueries
        };
    }

    function applySnapshot(message: AiMessageData, snap) {
        message.content = snap.content ?? "";
        message.rawContent = snap.rawContent ?? "";
        message.reasoning = snap.reasoning ?? "";
        // The clock is stored as a duration, so fake a pair that reproduces it.
        message.reasoningStartTime = (snap.reasoning ?? "").length > 0 ? 1 : 0;
        message.reasoningEndTime = (snap.reasoning ?? "").length > 0
            ? 1 + (snap.reasoningSeconds ?? 0) * 1000 : 0;
        message.reasoningTokens = snap.reasoningTokens ?? 0;
        message.model = snap.model ?? "";
        message.timestamp = snap.timestamp ?? 0;
        message.annotationSources = snap.annotationSources ?? [];
        message.searchQueries = snap.searchQueries ?? [];
    }

    /**
     * Regenerate an answer, keeping the one being replaced.
     *
     * Overwriting it meant the only way to compare two attempts was to remember
     * the first, and the only way back was to ask again and hope. The previous
     * answer becomes a variant and the message gains a 1/2 switcher.
     */
    function regenerateById(id) {
        const messageIndex = root.messageIDs.indexOf(id);
        if (messageIndex === -1) return;
        const message = root.messageByID[id];
        if (message.role !== "assistant") return;
        // If the message being regenerated is the one currently streaming, abort the
        // in-flight request first — otherwise removeMessagesRange destroys it under
        // the live requester and onExited writes into a freed object.
        if (requester.running && requester.message === message) {
            root.abortAll();
        }

        // Keep what's on screen, plus anything already stored, and drop the
        // follow-up turns that were answers to the version being replaced.
        const kept = [...(message.variants ?? [])];
        kept.splice(message.variantIndex, 0, root.snapshotOf(message));

        const countToRemove = root.messageIDs.length - messageIndex;
        root.removeMessagesRange(messageIndex, countToRemove);
        requester.pendingVariants = kept;
        requester.makeRequest();
    }

    /**
     * Show a stored answer. The live one is swapped into the store as it leaves,
     * so switching back and forth never loses either.
     */
    function selectVariant(id, index) {
        const message = root.messageByID[id];
        if (!message?.hasVariants) return;
        const clamped = Math.max(0, Math.min(index, message.variantCount - 1));
        if (clamped === message.variantIndex) return;

        const store = [...message.variants];
        // Put the live answer back where it came from, take the requested one out.
        store.splice(message.variantIndex, 0, root.snapshotOf(message));
        const incoming = store.splice(clamped, 1)[0];
        root.applySnapshot(message, incoming);
        message.variants = store;
        message.variantIndex = clamped;
        root.persistCurrentChat();
    }

    function createFunctionOutputMessage(name, output, includeOutputInChat = true) {
        const content = `[[ Output of ${name} ]]${includeOutputInChat ? ("\n\n" + output) : ""}`;
        return aiMessageComponent.createObject(root, {
            "role": "user",
            "content": content,
            "rawContent": content,
            "functionName": name,
            "functionResponse": output,
            "visibleToUser": false,
            "done": true,
        });
    }

    function addFunctionOutputMessage(name, output) {
        const aiMessage = createFunctionOutputMessage(name, output);
        const id = idForMessage(aiMessage);
        root.messageByID[id] = aiMessage;
        root.messageIDs = [...root.messageIDs, id];
    }

    function rejectCommand(message: AiMessageData) {
        if (!message.functionPending) return;
        message.functionPending = false;
        message.commandState = "rejected";
        addFunctionOutputMessage(message.functionName, Translation.tr("Command rejected by user"));
        requester.makeRequest();
    }

    function approveCommand(message: AiMessageData) {
        if (!message.functionPending) return;
        message.functionPending = false;
        message.commandState = "running";

        // Instead of creating a separate function output message,
        // we'll track output directly on the assistant message
        commandExecutionProc.assistantMessage = message;
        commandExecutionProc.outputMessage = createFunctionOutputMessage(message.functionName, "", false);
        const id = idForMessage(commandExecutionProc.outputMessage);
        root.messageByID[id] = commandExecutionProc.outputMessage; // Set object FIRST
        root.messageIDs = [...root.messageIDs, id]; // Then trigger the list update

        // A file tool has already turned its arguments into the script that will
        // carry them out; a shell command is its own script.
        commandExecutionProc.shellCommand = (message.commandRunScript ?? "").length > 0
            ? message.commandRunScript
            : message.functionCall.args.command;
        commandExecutionProc.running = true;
    }

    /**
     * Turn a file tool's arguments into a command, plus the one-liner the
     * transcript shows for it.
     *
     * Arguments reach the shell through a python heredoc rather than being
     * pasted into a command line — a path or a pattern is model output, and
     * model output inside `bash -c` is an injection waiting to happen. Only the
     * heredoc delimiter has to be kept out of the payload.
     */
    function _pyScript(body: string, argsObject: var): string {
        const payload = JSON.stringify(argsObject).split("FI_PY_EOF").join("FI_PY_");
        return "python3 - <<'FI_PY_EOF'\n"
            + "import json,sys,os,re,glob,subprocess\n"
            + `A = json.loads(r'''${payload.split("'''").join("")}''')\n`
            + body + "\nFI_PY_EOF\n";
    }

    function buildReadOnlyToolCommand(name: string, args: var): var {
        if (name === "read_file") {
            const path = args.path ?? "";
            if (path.length === 0) return { error: Translation.tr("Must provide `path`.") };
            const offset = Math.max(1, parseInt(args.offset ?? 1) || 1);
            const limit = Math.max(1, Math.min(2000, parseInt(args.limit ?? 2000) || 2000));
            return {
                display: path + (args.offset ? ` (from line ${offset})` : ""),
                command: root._pyScript(
                    "p = os.path.expanduser(A['path'])\n"
                    + "if not os.path.isfile(p): print('No such file: ' + p); sys.exit(0)\n"
                    + "with open(p, errors='replace') as f: lines = f.readlines()\n"
                    + "start = A['offset'] - 1\n"
                    + "sel = lines[start:start + A['limit']]\n"
                    + "if not sel: print('(no lines in that range; file has %d)' % len(lines))\n"
                    + "for i, l in enumerate(sel, start + 1): print('%6d\\t%s' % (i, l.rstrip('\\n')))\n"
                    + "if start + A['limit'] < len(lines): print('... %d more lines' % (len(lines) - start - A['limit']))",
                    { path: path, offset: offset, limit: limit })
            };
        }
        if (name === "list_files") {
            const pattern = args.pattern ?? "";
            if (pattern.length === 0) return { error: Translation.tr("Must provide `pattern`.") };
            return {
                display: pattern + (args.path ? ` in ${args.path}` : ""),
                command: root._pyScript(
                    "base = os.path.expanduser(A['path'])\n"
                    + "hits = glob.glob(os.path.join(base, A['pattern']), recursive=True)\n"
                    + "hits = [h for h in hits if os.path.isfile(h)]\n"
                    + "hits.sort(key=lambda h: -os.path.getmtime(h))\n"
                    + "print('\\n'.join(hits[:200]) if hits else 'No files matched.')\n"
                    + "if len(hits) > 200: print('... %d more' % (len(hits) - 200))",
                    { pattern: pattern, path: args.path ?? Quickshell.env("HOME") })
            };
        }
        if (name === "search_files") {
            const pattern = args.pattern ?? "";
            if (pattern.length === 0) return { error: Translation.tr("Must provide `pattern`.") };
            return {
                display: pattern + (args.path ? ` in ${args.path}` : ""),
                command: root._pyScript(
                    "cmd = ['grep','-rnE','--',A['pattern'],os.path.expanduser(A['path'])]\n"
                    + "if A['glob']: cmd[1:2] = ['-rnE','--include=' + A['glob']]\n"
                    + "r = subprocess.run(cmd, capture_output=True, text=True)\n"
                    + "out = r.stdout.splitlines()\n"
                    + "print('\\n'.join(out[:200]) if out else 'No matches.')\n"
                    + "if len(out) > 200: print('... %d more matches' % (len(out) - 200))",
                    { pattern: pattern, path: args.path ?? Quickshell.env("HOME"), glob: args.glob ?? "" })
            };
        }
        return { error: Translation.tr("Unknown read tool: %1").arg(name) };
    }

    function buildWriteToolCommand(name: string, args: var): var {
        const path = args.path ?? "";
        if (path.length === 0) return { error: Translation.tr("Must provide `path`.") };
        if (name === "write_file") {
            const content = args.content ?? "";
            const lineCount = content.split("\n").length;
            return {
                display: path,
                judgeText: `write ${lineCount} lines to ${path}`,
                preview: content.length > 1200 ? content.slice(0, 1200) + "\n…" : content,
                command: root._pyScript(
                    "p = os.path.expanduser(A['path'])\n"
                    + "os.makedirs(os.path.dirname(p) or '.', exist_ok=True)\n"
                    + "existed = os.path.isfile(p)\n"
                    + "open(p,'w').write(A['content'])\n"
                    + "print(('Overwrote ' if existed else 'Created ') + p + ' (%d lines)' % A['content'].count(chr(10)))",
                    { path: path, content: content })
            };
        }
        const oldStr = args.old_string ?? "";
        const newStr = args.new_string ?? "";
        if (oldStr.length === 0) return { error: Translation.tr("Must provide `old_string`.") };
        return {
            display: path,
            judgeText: `edit ${path}`,
            preview: `- ${oldStr.split("\n")[0]}\n+ ${newStr.split("\n")[0]}`,
            command: root._pyScript(
                "p = os.path.expanduser(A['path'])\n"
                + "if not os.path.isfile(p): print('No such file: ' + p); sys.exit(1)\n"
                + "s = open(p, errors='replace').read()\n"
                + "n = s.count(A['old'])\n"
                + "if n == 0: print('old_string not found in ' + p); sys.exit(1)\n"
                + "if n > 1 and not A['all']: print('old_string appears %d times; pass replace_all or make it unique' % n); sys.exit(1)\n"
                + "s = s.replace(A['old'], A['new']) if A['all'] else s.replace(A['old'], A['new'], 1)\n"
                + "open(p,'w').write(s)\n"
                + "print('Replaced %d occurrence(s) in %s' % (n if A['all'] else 1, p))",
                { path: path, old: oldStr, new: newStr, all: args.replace_all === true })
        };
    }

    Process {
        id: readToolProc
        property AiMessageData message
        property string functionName: ""
        property string collected: ""
        stdout: SplitParser {
            onRead: (line) => { readToolProc.collected += line + "\n"; }
        }
        onExited: (exitCode, exitStatus) => {
            const out = readToolProc.collected.trim();
            if (readToolProc.message) {
                readToolProc.message.commandOutput = out.length > 4000 ? out.slice(0, 4000) + "\n…" : out;
                readToolProc.message.commandExitCode = exitCode;
                readToolProc.message.commandState = exitCode === 0 ? "done" : "failed";
            }
            root.addFunctionOutputMessage(readToolProc.functionName,
                out.length > 0 ? out : Translation.tr("(no output)"));
            readToolProc.collected = "";
            if (root.aborted) { root.aborted = false; return; }
            requester.makeRequest();
        }
    }

    // Command safety pipeline (whitelist / blacklist / Gemini judge / YOLO + audit log)
    property CommandSafety commandSafety: CommandSafety {}

    // Durable facts the model was asked to keep (see AiMemory). Small and rarely
    // changed, so it earns its place in the cached prefix — unlike a rolling
    // recap of recent chats, which changes every time a chat ends.
    property AiMemory memory: AiMemory {}

    // MCP servers and the tools they contribute (see McpManager).
    property McpManager mcp: McpManager {
        onCallFinished: (toolName, ok, text) => {
            root.addFunctionOutputMessage(toolName, ok ? text : `Error: ${text}`);
            if (root.aborted) { root.aborted = false; return; }
            requester.makeRequest();
        }
    }

    function isDangerousCommand(cmd) {
        return commandSafety.isBlacklisted(cmd);
    }

    // Kept for /yolo, but it moves the permission mode rather than reaching past
    // it — two switches for one behaviour is how they end up disagreeing.
    function setYolo(enabled) {
        if (enabled) {
            root.setPermissionMode("yolo");
            root.addMessage(Translation.tr("⚠️ **Yolo mode** — every command the AI runs is auto-approved, including destructive ones. You accept full responsibility. Shift+Tab or `/mode auto` to step back."), root.interfaceRole);
        } else if (root.permissionMode === "yolo") {
            root.setPermissionMode("auto");
        }
    }

    Process {
        id: commandExecutionProc
        property string shellCommand: ""
        property AiMessageData assistantMessage
        property AiMessageData outputMessage
        property string collectedOutput: ""
        property int maxOutputChars: 8000 // Truncate command output to prevent huge context
        command: ["bash", "-c", shellCommand]
        stdout: SplitParser {
            onRead: (output) => {
                // Strip ANSI escape codes (colors, cursor moves, etc)
                const cleanOutput = output.replace(/\u001b\[[0-9;]*[a-zA-Z]/g, "");
                
                commandExecutionProc.collectedOutput += cleanOutput + "\n";
                // Truncate if too large — keep last N chars
                if (commandExecutionProc.collectedOutput.length > commandExecutionProc.maxOutputChars) {
                    commandExecutionProc.collectedOutput = "[...truncated...]\n" + commandExecutionProc.collectedOutput.slice(-commandExecutionProc.maxOutputChars);
                }
                // Update the hidden function output message for API context
                commandExecutionProc.outputMessage.functionResponse = commandExecutionProc.collectedOutput;
                const outputContent = `[[ Output of ${commandExecutionProc.outputMessage.functionName} ]]\n\n${commandExecutionProc.collectedOutput}`;
                commandExecutionProc.outputMessage.rawContent = outputContent;
                commandExecutionProc.outputMessage.content = outputContent;
                // Live tail in the block. The full output still goes to the model.
                if (commandExecutionProc.assistantMessage) {
                    commandExecutionProc.assistantMessage.commandOutput =
                        commandExecutionProc.collectedOutput.trim().split("\n").slice(-8).join("\n");
                }
            }
        }
        onExited: (exitCode, exitStatus) => {
            // The output/assistant messages may have been destroyed by clearMessages /
            // abortAll while the process was running — guard every access.
            if (commandExecutionProc.outputMessage) {
                commandExecutionProc.outputMessage.functionResponse += `[[ Command exited with code ${exitCode} (${exitStatus}) ]]\n`;
            }
            if (commandExecutionProc.assistantMessage) {
                const msg = commandExecutionProc.assistantMessage;
                msg.commandOutput = commandExecutionProc.collectedOutput.trim().split("\n").slice(-12).join("\n");
                msg.commandExitCode = exitCode;
                msg.commandState = exitCode === 0 ? "done" : "failed";
            }
            commandExecutionProc.collectedOutput = "";
            if (root.aborted) { root.aborted = false; return; }
            requester.makeRequest();
        }
    }

    /**
     * Web search, for the function-calling tool set.
     *
     * The command here used to be a curl of html.duckduckgo.com piped through
     * grep for `<a class="result__snippet">`. That endpoint now answers a bare
     * landing page to GET and a 202 challenge to POST, so the pipeline matched
     * nothing and every single search reported "No results found" — the tool
     * ran, which is why something flickered in the UI, and then handed the model
     * an empty answer. lite.duckduckgo and the public SearXNG instances are
     * blocked or rate-limited the same way, so the fix is a maintained client
     * rather than a different site to scrape.
     *
     * StdioCollector rather than SplitParser: the script emits one JSON object,
     * and SplitParser is line-oriented — it happens to work for a single line
     * and silently loses the delimiters the moment the payload contains any.
     */
    Process {
        id: webSearchProc
        property string query: ""
        property AiMessageData message
        property string functionName: "web_search_preview"

        stdout: StdioCollector {
            id: webSearchOut
            onStreamFinished: {
                let response;
                try {
                    const parsed = JSON.parse(webSearchOut.text);
                    if (parsed.error) {
                        response = Translation.tr("Search failed: %1").arg(parsed.error);
                    } else if (!parsed.results || parsed.results.length === 0) {
                        response = Translation.tr("No results found for \"%1\".").arg(webSearchProc.query);
                    } else {
                        // Numbered, with the URL on its own line, so the model can
                        // quote a result back to fetch_url without reconstructing
                        // it out of prose.
                        const lines = parsed.results.map((r, i) =>
                            `${i + 1}. ${r.title}\n   ${r.url}\n   ${r.snippet}`);
                        response = Translation.tr("Search results for \"%1\":\n\n%2")
                            .arg(webSearchProc.query).arg(lines.join("\n\n"))
                            + "\n\n" + Translation.tr("Use fetch_url on whichever of these actually answers the question — the snippets above are previews, not the page.");
                    }
                } catch (e) {
                    // A crashed helper must still produce something the model can
                    // act on; silence reads to it as "the web has nothing".
                    response = Translation.tr("Search failed: the helper returned nothing usable.");
                }
                // Cleared on every path, including the failures — a chip stuck
                // spinning forever is worse than one that stops on a bad result.
                if (webSearchProc.message) {
                    webSearchProc.message.pendingToolQueries =
                        webSearchProc.message.pendingToolQueries.filter(q => q !== webSearchProc.query);
                }
                root.addFunctionOutputMessage(webSearchProc.functionName, response);
                if (root.aborted) { root.aborted = false; return; }
                requester.makeRequest();
            }
        }
    }

    /**
     * Read a page the search turned up — the second half of the search/fetch
     * pair every assistant with web access has, and the half this one was
     * missing. Without it the model could only ever answer from three-line
     * snippets, which is why its web answers were vague even when the search
     * worked.
     */
    Process {
        id: fetchUrlProc
        property string url: ""
        property AiMessageData message
        property string functionName: "fetch_url"

        stdout: StdioCollector {
            id: fetchUrlOut
            onStreamFinished: {
                let response;
                try {
                    const parsed = JSON.parse(fetchUrlOut.text);
                    if (parsed.error) {
                        response = Translation.tr("Could not read %1: %2").arg(fetchUrlProc.url).arg(parsed.error);
                    } else if (!parsed.text || parsed.text.length === 0) {
                        response = Translation.tr("%1 returned no readable text.").arg(fetchUrlProc.url);
                    } else {
                        response = `${parsed.title || fetchUrlProc.url}\n${parsed.url}\n\n${parsed.text}`
                            + (parsed.truncated ? "\n\n" + Translation.tr("[truncated]") : "");
                    }
                } catch (e) {
                    response = Translation.tr("Could not read %1: the helper returned nothing usable.").arg(fetchUrlProc.url);
                }
                if (fetchUrlProc.message) {
                    fetchUrlProc.message.pendingToolQueries =
                        fetchUrlProc.message.pendingToolQueries.filter(q => q !== fetchUrlProc.url);
                }
                root.addFunctionOutputMessage(fetchUrlProc.functionName, response);
                if (root.aborted) { root.aborted = false; return; }
                requester.makeRequest();
            }
        }
    }

    /**
     * Fold the MCP servers' tools into the built-in set, in whichever shape the
     * provider wants. Only for the function-calling tool set — Google's search
     * grounding is mutually exclusive with function declarations, so adding to
     * it would break search rather than extend it.
     */
    function withMcpTools(builtin, apiFormat) {
        const declarations = root.mcp?.toolDeclarations ?? [];
        if (declarations.length === 0) return builtin;
        if (root.currentTool !== "functions") return builtin;

        if (apiFormat === "gemini") {
            const base = builtin?.[0]?.functionDeclarations ?? [];
            return [{ "functionDeclarations": [...base, ...declarations] }];
        }
        return [...builtin, ...declarations.map(tool => ({
            "type": "function",
            "function": {
                "name": tool.name,
                "description": tool.description,
                "parameters": tool.parameters
            }
        }))];
    }

    function handleFunctionCall(name, args: var, message: AiMessageData) {
        // An MCP tool is anything a connected server claims by name. Checked
        // first: a server is free to offer something called run_shell_command,
        // and the prefix is what disambiguates it.
        if (root.mcp?.isMcpTool(name)) {
            message.functionName = name;
            root.mcp.callTool(name, args ?? {});
            return;
        }

        if (name === "switch_to_search_mode") {
            root.currentTool = "search";
            root.postResponseHook = () => {
                root.currentTool = Qt.binding(function() { return Config?.options.ai.tool ?? "search"; });
            };
            addFunctionOutputMessage(name, Translation.tr("Switched to search mode. Continue with the user's request."))
            requester.makeRequest();
        } else if (name === "web_search_preview") {
            // OpenAI search tool — run a quick web search and return results
            const query = args?.query;
            if (!query || query.length === 0) {
                addFunctionOutputMessage(name, Translation.tr("No query provided."));
                requester.makeRequest();
                return;
            }
            // Show the query as a chip, the same way provider-side search is shown.
            message.searchQueries = [...message.searchQueries, query];
            message.pendingToolQueries = [...message.pendingToolQueries, query];
            webSearchProc.query = query;
            webSearchProc.message = message;
            webSearchProc.functionName = name;
            webSearchProc.command = ["bash", Quickshell.shellPath("scripts/ai/web-search-venv.sh"),
                query, "--max-results", "6"];
            webSearchProc.running = true;
        } else if (name === "fetch_url") {
            const url = args?.url;
            if (!url || url.length === 0) {
                addFunctionOutputMessage(name, Translation.tr("No URL provided."));
                requester.makeRequest();
                return;
            }
            // Same chip as a search, so the transcript shows the page being read
            // rather than a silent gap while the model waits on it.
            message.searchQueries = [...message.searchQueries, url];
            message.pendingToolQueries = [...message.pendingToolQueries, url];
            fetchUrlProc.message = message;
            fetchUrlProc.url = url;
            fetchUrlProc.functionName = name;
            fetchUrlProc.command = ["bash", Quickshell.shellPath("scripts/ai/fetch-url-venv.sh"),
                url, "--max-chars", "6000"];
            fetchUrlProc.running = true;
        } else if (name === "get_shell_config") {
            const configJson = CF.ObjectUtils.toPlainObject(Config.options)
            addFunctionOutputMessage(name, JSON.stringify(configJson));
            requester.makeRequest();
        } else if (name === "set_shell_config") {
            if (!args.key || !args.value) {
                addFunctionOutputMessage(name, Translation.tr("Invalid arguments. Must provide `key` and `value`."));
                requester.makeRequest();
                return;
            }
            const key = args.key;
            const value = args.value;
            Config.setNestedValue(key, value);
            addFunctionOutputMessage(name, Translation.tr("Config updated: %1 = %2").arg(key).arg(value));
            requester.makeRequest();
        } else if (name === "remember") {
            const fact = args?.fact ?? "";
            const stored = root.memory.remember(fact);
            addFunctionOutputMessage(name, stored
                ? Translation.tr("Remembered. It will be there in future chats.")
                : Translation.tr("Not stored — it was empty or already known."));
            if (stored) {
                root.addDivider(Translation.tr("Remembered: %1").arg(root.memory.entries[root.memory.entries.length - 1].text),
                    "bookmark_added", false, "");
            }
            requester.makeRequest();
        } else if (name === "recall_memory") {
            const entries = root.memory.entries ?? [];
            addFunctionOutputMessage(name, entries.length === 0
                ? Translation.tr("Nothing remembered yet.")
                : entries.map(e => `${e.id}: ${e.text}`).join("\n"));
            requester.makeRequest();
        } else if (name === "forget_memory") {
            const id = args?.id ?? "";
            const gone = id.length > 0 && root.memory.forget(id);
            addFunctionOutputMessage(name, gone
                ? Translation.tr("Forgotten.")
                : Translation.tr("No entry with that id. Call `recall_memory` for the current list."));
            requester.makeRequest();
        } else if (name === "read_file" || name === "list_files" || name === "search_files") {
            // Read-only, so they run without asking — the same way Claude Code's
            // Read, Glob and Grep don't stop to ask. They still show up as steps.
            const spec = root.toolSpecs.find(s => s.name === name);
            const built = root.buildReadOnlyToolCommand(name, args ?? {});
            if (built.error) {
                addFunctionOutputMessage(name, built.error);
                requester.makeRequest();
                return;
            }
            message.commandTitle = spec?.label ?? name;
            message.commandShowPrompt = false;
            message.commandText = built.display;
            message.commandOutput = "";
            message.commandExitCode = 0;
            message.commandVerdict = "";
            message.commandState = "running";
            message.functionName = name;
            readToolProc.message = message;
            readToolProc.functionName = name;
            readToolProc.collected = "";
            readToolProc.command = ["bash", "-c", built.command];
            readToolProc.running = true;
        } else if (name === "write_file" || name === "edit_file") {
            const spec = root.toolSpecs.find(s => s.name === name);
            const built = root.buildWriteToolCommand(name, args ?? {});
            if (built.error) {
                addFunctionOutputMessage(name, built.error);
                requester.makeRequest();
                return;
            }
            message.commandTitle = spec?.label ?? name;
            message.commandShowPrompt = false;
            message.commandText = built.display;
            message.commandOutput = built.preview;
            message.commandExitCode = 0;
            message.commandState = "pending";
            message.functionPending = true;
            message.functionName = name;
            message.commandRunScript = built.command;

            if (root.planMode) {
                message.commandState = "rejected";
                message.commandVerdict = Translation.tr("Plan mode — nothing is written");
                message.functionPending = false;
                addFunctionOutputMessage(name, Translation.tr(
                    "Plan mode is on, so nothing was written. Do not try again. "
                    + "Describe the change instead."));
                requester.makeRequest();
                return;
            }

            // Changing a file on disk is as consequential as a shell command, so
            // it goes through the same gate rather than around it.
            const geminiKey = root.apiKeys ? (root.apiKeys["gemini"] ?? "") : "";
            commandSafety.evaluate(built.judgeText, geminiKey,
                reason => {
                    message.commandVerdict = reason;
                    message.commandAutoApproved = true;
                    root.approveCommand(message);
                },
                reason => {
                    message.commandVerdict = reason;
                    message.commandAutoApproved = false;
                });
        } else if (name === "run_shell_command") {
            if (!args.command || args.command.length === 0) {
                addFunctionOutputMessage(name, Translation.tr("Invalid arguments. Must provide `command`."));
                return;
            }
            // Plan mode never runs anything. Refusing at the tool boundary rather
            // than trusting the prompt means it holds even when the model forgets.
            if (root.planMode) {
                message.commandText = args.command;
                message.commandState = "rejected";
                message.commandVerdict = Translation.tr("Plan mode — nothing runs");
                addFunctionOutputMessage(name, Translation.tr(
                    "Plan mode is on, so no command was run. Do not try again. "
                    + "Write out the plan instead: the commands you would run, in order, "
                    + "each with one line on what it does and what it changes."));
                requester.makeRequest();
                return;
            }

            message.commandText = args.command;
            message.commandOutput = "";
            message.commandExitCode = 0;
            message.commandVerdict = "";
            message.commandState = "pending";
            message.functionPending = true;
            message.functionName = name; // Ensure functionName is set for UI usage

            // Three-tier safety pipeline: YOLO / blacklist / Gemini judge (see CommandSafety.qml)
            const geminiKey = root.apiKeys ? (root.apiKeys["gemini"] ?? "") : "";
            commandSafety.evaluate(args.command, geminiKey,
                reason => { // allow
                    message.commandVerdict = reason;
                    message.commandAutoApproved = true;
                    root.approveCommand(message);
                },
                reason => { // confirm — leave the Approve/Reject buttons up for the user
                    message.commandVerdict = reason;
                    message.commandAutoApproved = false;
                });
        } else if (name === "ask_user_question") {
            const parsed = root.normaliseAskQuestions(args);
            if (parsed.length === 0) {
                addFunctionOutputMessage(name, Translation.tr(
                    "Invalid arguments. Provide `questions`: a list of objects, each with `question` and 2 to 4 `options`."));
                requester.makeRequest();
                return;
            }
            message.askQuestions = parsed;
            message.askPending = true;
            message.askByReply = false;
            message.functionName = name;
            // No requester.makeRequest() here — answerQuestion() resumes the
            // turn once the user actually picks something.
        } else {
            root.addMessage(Translation.tr("Unknown function call: %1").arg(name), root.interfaceRole);
        }
    }

    /**
     * Accept whatever shape the model sent and return a clean question list.
     *
     * Models get this wrong in predictable ways — a bare `question`/`options`
     * pair instead of a list, options as plain strings instead of objects — and
     * refusing those costs a whole turn to say so. They're all unambiguous, so
     * they're accepted and normalised rather than rejected.
     */
    function normaliseAskQuestions(args): var {
        let raw = args?.questions;
        if (!Array.isArray(raw)) {
            raw = (args?.question ?? "").length > 0
                ? [{ question: args.question, options: args.options, multiSelect: args.multiSelect }]
                : [];
        }
        const out = [];
        for (const q of raw.slice(0, 4)) {
            if (!q) continue;
            const text = typeof q === "string" ? q : (q.question ?? "");
            if (text.length === 0) continue;
            const opts = [];
            for (const o of (Array.isArray(q.options) ? q.options : []).slice(0, 4)) {
                if (typeof o === "string") {
                    if (o.length > 0) opts.push({ label: o, description: "" });
                } else if (o && (o.label ?? "").length > 0) {
                    opts.push({ label: o.label, description: o.description ?? "" });
                }
            }
            if (opts.length < 2) continue;
            out.push({
                question: text,
                header: (q.header ?? "").slice(0, 16),
                multiSelect: q.multiSelect === true,
                options: opts
            });
        }
        return out;
    }

    /** Every question answered? */
    function askIsComplete(message: AiMessageData): bool {
        const qs = message.askQuestions ?? [];
        const answers = message.askAnswers ?? ({});
        for (let i = 0; i < qs.length; i++) {
            if ((answers[i] ?? []).length === 0) return false;
        }
        return qs.length > 0;
    }

    /** Toggle one option. Single-select replaces, multi-select adds or removes. */
    function toggleAskOption(message: AiMessageData, questionIndex: int, label: string): void {
        if (!message.askPending) return;
        const qs = message.askQuestions ?? [];
        const multi = qs[questionIndex]?.multiSelect === true;
        const answers = Object.assign({}, message.askAnswers ?? ({}));
        const current = (answers[questionIndex] ?? []).slice();
        const at = current.indexOf(label);
        if (multi) {
            if (at === -1) current.push(label);
            else current.splice(at, 1);
            answers[questionIndex] = current;
        } else {
            answers[questionIndex] = at === -1 ? [label] : [];
        }
        message.askAnswers = answers;
        // A single question with one answer needs no confirm step — picking it
        // is the whole interaction. Anything else waits for the button.
        if (!multi && qs.length === 1 && (answers[questionIndex] ?? []).length > 0) {
            root.submitAskAnswers(message);
        }
    }

    function formatAskAnswers(message: AiMessageData): string {
        const qs = message.askQuestions ?? [];
        const answers = message.askAnswers ?? ({});
        return qs.map((q, i) => `${q.question}\n→ ${(answers[i] ?? []).join(", ")}`).join("\n\n");
    }

    function submitAskAnswers(message: AiMessageData): void {
        if (!message.askPending) return;
        if (!root.askIsComplete(message)) return;
        message.askPending = false;
        const summary = root.formatAskAnswers(message);
        if (message.askByReply) {
            // Claude Code owns the tool call; there is no result to hand back to
            // it, so the answer goes in as the next thing the user says.
            root.sendUserMessage(summary);
            return;
        }
        addFunctionOutputMessage(message.functionName, summary);
        requester.makeRequest();
    }

    /** Old chats stored a single question and a single answer. */
    function migrateLegacyAsk(message: AiMessageData): void {
        if ((message.askQuestions?.length ?? 0) > 0) return;
        if ((message.askQuestion ?? "").length === 0) return;
        message.askQuestions = [{
            question: message.askQuestion,
            header: "",
            multiSelect: false,
            options: (message.askOptions ?? []).map(o => ({ label: o, description: "" }))
        }];
        if ((message.askAnswer ?? "").length > 0) message.askAnswers = { 0: [message.askAnswer] };
    }

    function chatToJson() {
        return root.messageIDs
            .filter(id => root.messageByID[id] != null)
            .map(id => {
                const message = root.messageByID[id]
                return ({
                    "role": message.role,
                    "rawContent": message.rawContent,
                    "fileMimeType": message.fileMimeType,
                    "fileUri": message.fileUri,
                    "fileTextContent": message.fileTextContent,
                    "localFilePath": message.localFilePath,
                    "model": message.model,
                    "done": true,
                    "timestamp": message.timestamp,
                    "reasoning": message.reasoning,
                    "reasoningSeconds": message.reasoningSeconds,
                    "reasoningTokens": message.reasoningTokens,
                    "annotations": message.annotations,
                    "annotationSources": message.annotationSources,
                    "functionName": message.functionName,
                    "functionCall": message.functionCall,
                    "functionCallParts": message.functionCallParts,
                    "functionResponse": message.functionResponse,
                    "visibleToUser": message.visibleToUser,
                    "dividerText": message.dividerText,
                    "dividerIcon": message.dividerIcon,
                    "dividerKey": message.dividerKey,
                    // What ran, so a reopened chat still shows the commands rather
                    // than a run of empty assistant turns. Output is capped: the
                    // model already has the full text in its function response.
                    "commandState": message.commandState,
                    "commandText": message.commandText,
                    "commandExitCode": message.commandExitCode,
                    "commandVerdict": message.commandVerdict,
                    "commandOutput": (message.commandOutput ?? "").slice(-2000),
                    "variants": message.variants,
                    "toolCalls": message.toolCalls,
                    "variantIndex": message.variantIndex,
                    "askQuestions": message.askQuestions,
                    "askAnswers": message.askAnswers,
                    "askQuestion": message.askQuestion,
                    "askOptions": message.askOptions,
                    "askAnswer": message.askAnswer,
                })
            })
    }

    ChatStore {
        id: chatStore
        chatsDir: Directories.aiChats
    }

    // Identity of the conversation on screen. Empty id means "not written to disk
    // yet" — an untouched new chat leaves no file behind.
    property string currentChatId: ""
    property string currentChatTitle: ""
    property string currentChatDraft: ""
    property alias chatIndex: chatStore.index

    function currentChatDisplayTitle() {
        if (root.currentChatTitle.length > 0) return root.currentChatTitle;
        return Translation.tr("New chat");
    }

    /**
     * Autosave. Called after every answer, every message edit, and on send —
     * losing a conversation to a crash or a restart is not acceptable, and the
     * write is a single small file.
     */
    /**
     * True once anything has actually been said. Interface lines — mode changes,
     * command output, error notices — are commentary on a conversation, not one
     * themselves; a chat holding nothing else is what you get from cycling a
     * setting on a fresh tab, and it has no business in the history list.
     */
    readonly property bool currentChatHasConversation: {
        for (let i = 0; i < root.messageIDs.length; i++) {
            const role = root.messageByID[root.messageIDs[i]]?.role;
            if (role === "user" || role === "assistant") return true;
        }
        return false;
    }

    function persistCurrentChat() {
        if (!root.currentChatHasConversation) {
            // Nothing to keep. If the chat had already been written, drop the file
            // rather than leaving an empty husk in the list.
            if (root.currentChatId.length > 0) {
                chatStore.remove(root.currentChatId);
                root.currentChatId = "";
            }
            return;
        }
        if (root.currentChatId.length === 0) {
            root.currentChatId = chatStore.newId();
        }
        const claudeCode = root.apiStrategies["claude-code"];
        chatStore.save({
            "id": root.currentChatId,
            "title": root.currentChatTitle,
            "createdAt": root.currentChatCreatedAt > 0 ? root.currentChatCreatedAt : Date.now(),
            "model": root.currentModelId,
            "draft": root.currentChatDraft,
            "sessionSummary": root.sessionSummary,
            // Claude Code keeps the transcript on its side, keyed by session id and
            // working directory; without both, reopening a chat starts a new one.
            "claudeCodeSessionId": claudeCode?.sessionId ?? "",
            "claudeCodeCwd": claudeCode?.sessionCwd ?? "",
            "messages": root.chatToJson()
        });
        root.maybeGenerateTitle();
    }

    property double currentChatCreatedAt: 0

    /**
     * Loads a chat by store id, replacing whatever is on screen.
     */
    function loadChatById(id) {
        const chat = chatStore.load(id);
        if (!chat) {
            // Deliberately not addMessage(): that appends to whatever conversation
            // is open and persists it, so a failed open wrote its own error message
            // into the user's saved chat. And deliberately not remove(): a read can
            // fail for reasons that have nothing to do with the file still being
            // there, and deleting it would turn a bad read into lost history.
            console.log("[AI] No readable chat for id:", id);
            return false;
        }
        root.clearMessages();
        root.currentChatId = chat.id ?? id;
        root.currentChatTitle = chat.title ?? "";
        root.titleGenerated = root.currentChatTitle.length > 0;
        root.currentChatCreatedAt = chat.createdAt ?? Date.now();
        root.currentChatDraft = chat.draft ?? "";
        root.sessionSummary = chat.sessionSummary ?? "";
        const claudeCode = root.apiStrategies["claude-code"];
        if (claudeCode) {
            claudeCode.sessionId = chat.claudeCodeSessionId ?? "";
            claudeCode.sessionCwd = chat.claudeCodeCwd ?? "";
        }
        root.restoreMessages(chat.messages ?? []);
        root.chatOpened(root.currentChatId);
        return true;
    }

    signal chatOpened(string id)

    /**
     * Rebuilds live message objects from their saved form.
     */
    function restoreMessages(saveData) {
        if (!Array.isArray(saveData)) return;
        const saveIds = saveData.map((_, i) => `loaded_${Date.now()}_${i}`);
        // Populate the map first; assigning messageIDs triggers the UI rebuild,
        // and delegates need messageByID[id] to be live by then.
        for (let i = 0; i < saveData.length; i++) {
            const message = saveData[i];
            if (!message) continue;
            // rawContent is what goes back to the model; the displayed content is
            // it minus internal markers and any inlined <think> tags. Older saves
            // predate the reasoning field, so recover it from the tags on load.
            const rawContent = message.rawContent ?? "";
            const marked = rawContent.replace(/\[\[\s*(Function|Output of).*?\s*\]\]\n?/g, "").trim();
            const split = CF.StringUtils.extractThinkTags(marked);
            const reasoning = (message.reasoning?.length > 0) ? message.reasoning : split.reasoning;
            // Fake a start/end pair that reproduces the saved duration; a non-zero
            // end is also what keeps reasoningActive false on restored messages.
            const reasoningSeconds = message.reasoningSeconds ?? 0;
            root.messageByID[saveIds[i]] = root.aiMessageComponent.createObject(root, {
                "role": message.role,
                "rawContent": rawContent,
                "content": split.content.trim(),
                "reasoning": reasoning,
                "reasoningStartTime": reasoning.length > 0 ? 1 : 0,
                "reasoningEndTime": reasoning.length > 0 ? 1 + reasoningSeconds * 1000 : 0,
                "reasoningTokens": message.reasoningTokens ?? 0,
                "fileMimeType": message.fileMimeType,
                "fileUri": message.fileUri,
                "fileTextContent": message.fileTextContent ?? "",
                "localFilePath": message.localFilePath,
                "model": message.model,
                "done": message.done ?? true,
                "timestamp": message.timestamp ?? 0,
                "annotations": message.annotations,
                "annotationSources": message.annotationSources,
                "functionName": message.functionName,
                "functionCall": message.functionCall,
                "functionResponse": message.functionResponse,
                "visibleToUser": message.visibleToUser,
                "dividerText": message.dividerText ?? "",
                "dividerIcon": message.dividerIcon ?? "",
                "dividerKey": message.dividerKey ?? "",
                // A command that was still awaiting approval when the chat was
                // saved is not resurrected as pending — the turn it belonged to is
                // long over, so it reads as history.
                "commandState": (message.commandState === "pending" || message.commandState === "running")
                    ? "rejected" : (message.commandState ?? ""),
                "commandText": message.commandText ?? "",
                "commandExitCode": message.commandExitCode ?? 0,
                "commandVerdict": message.commandVerdict ?? "",
                "commandOutput": message.commandOutput ?? "",
                "variants": message.variants ?? [],
                "toolCalls": message.toolCalls ?? [],
                "variantIndex": message.variantIndex ?? 0,
                "askQuestions": message.askQuestions ?? [],
                "askAnswers": message.askAnswers ?? ({}),
                "askQuestion": message.askQuestion ?? "",
                "askOptions": message.askOptions ?? [],
                // Never restored as pending: there's no live request left to
                // resume, so an unanswered question reopens as history, not
                // as something you can still click.
                "askPending": false,
                "askAnswer": message.askAnswer ?? "",
            });
            // Restore Gemini thought signature data (dynamic props, set after creation)
            if (message.functionCallParts) root.messageByID[saveIds[i]].functionCallParts = message.functionCallParts;
            // Chats saved before questions could have more than one part.
            root.migrateLegacyAsk(root.messageByID[saveIds[i]]);
            // Chats saved before hideIfEmpty existed still carry tool-call turns
            // marked visible with nothing in them.
            root.hideIfEmpty(root.messageByID[saveIds[i]]);
        }
        root.messageIDs = saveIds;
    }

    /**
     * /save NAME — names the conversation on screen. There is no separate "saved"
     * state any more: everything is already on disk, so this is a rename.
     */
    function saveChat(chatName) {
        const name = (chatName ?? "").trim();
        if (name.length === 0) return;
        if (titleProc.targetChatId === root.currentChatId) titleProc.targetChatId = "";
        root.currentChatTitle = name;
        root.titleGenerated = true; // An explicit name is never overwritten by the auto-titler
        root.persistCurrentChat();
        root.addMessage(Translation.tr("Chat named **%1** ✓").arg(name), root.interfaceRole);
    }

    /**
     * /load NAME — opens a chat by title (or id).
     */
    function loadChat(chatName) {
        const name = (chatName ?? "").trim();
        if (name.length === 0) return;
        const id = chatStore.findByName(name);
        if (!id) {
            root.addMessage(Translation.tr("No chat matching '%1'.").arg(name), root.interfaceRole);
            return;
        }
        root.persistCurrentChat(); // Don't lose what's on screen
        root.loadChatById(id);
    }

    /**
     * /clear — throw this conversation away rather than filing it. Distinct from
     * /new, which keeps it in the list.
     */
    function discardCurrentChat() {
        if (titleProc.targetChatId === root.currentChatId) titleProc.targetChatId = "";
        if (root.currentChatId.length > 0) chatStore.remove(root.currentChatId);
        memorySummaryTimer.stop();
        root.clearMessages();
        root.currentChatId = "";
        root.currentChatTitle = "";
        root.currentChatCreatedAt = 0;
        root.currentChatDraft = "";
        root.titleGenerated = false;
        root.chatOpened("");
    }

    function deleteChat(id) {
        if (id === root.currentChatId) {
            root.discardCurrentChat();
            return;
        }
        if (titleProc.targetChatId === id) titleProc.targetChatId = "";
        chatStore.remove(id);
    }

    function renameChat(id, title) {
        // A delayed auto-title must never overwrite a manual rename.
        if (titleProc.targetChatId === id) titleProc.targetChatId = "";
        if (id === root.currentChatId) {
            root.currentChatTitle = title;
            root.titleGenerated = true;
            root.persistCurrentChat();
            return;
        }
        const chat = chatStore.load(id);
        if (!chat) return;
        chat.title = title;
        chatStore.save(chat);
    }

    /**
     * Headless control over the chat, for scripting and for driving the sidebar
     * from a keybind without going through the input field.
     */
    IpcHandler {
        target: "ai"

        function list(): string {
            return (chatStore.index ?? [])
                .map(e => `${e.id}\t${e.title || e.preview || "(untitled)"}\t${e.messageCount}`)
                .join("\n");
        }

        function open(id: string): string {
            if (!id || id.length === 0) return "usage: open <chat id>";
            root.persistCurrentChat();
            return root.loadChatById(id) ? `opened ${id}` : `no such chat: ${id}`;
        }

        function newChat(): string {
            root.newChat();
            return "ok";
        }

        function send(message: string): string {
            // An attachment on its own is a message; only nothing at all isn't.
            if ((!message || message.trim().length === 0) && root.pendingFilePath.length === 0) {
                return "nothing to send";
            }
            // Route slash commands through the same handler the input box uses.
            // Without this, `ipc call ai send "/new"` posted the literal text to
            // the model — the one thing the caller definitely didn't mean.
            if (message.trim().startsWith("/")) {
                root.commandRequested(message.trim());
                return "ran";
            }
            root.queueUserMessage(message);
            return "sent";
        }

        function current(): string {
            return `${root.currentChatId}\t${root.currentChatDisplayTitle()}`;
        }

        function chats(): string {
            root.chatListRequested();
            return "ok";
        }

        function settings(): string {
            root.settingsRequested();
            return "ok";
        }

        function mode(name: string): string {
            if (!name || name.length === 0) return root.permissionMode;
            root.setPermissionMode(name.toLowerCase());
            return root.permissionMode;
        }

        function export_(): string {
            root.exportChat();
            return "exporting";
        }
    }

    // Raised by `ipc call ai chats`; the sidebar's history sheet listens for it.
    signal chatListRequested
    // Raised for slash commands arriving over IPC; the chat page owns the table
    // of commands, so it is the one that can run them.
    signal commandRequested(string text)

    /**
     * The message whose command is waiting on the user, if any. There is at most
     * one: a turn ends at its tool call, so nothing else can be asked until this
     * one is answered.
     */
    function pendingCommandMessage() {
        for (let i = root.messageIDs.length - 1; i >= 0; i--) {
            const message = root.messageByID[root.messageIDs[i]];
            if (message?.functionPending) return message;
        }
        return null;
    }

    function approvePendingCommand() {
        const message = root.pendingCommandMessage();
        if (!message) return false;
        root.approveCommand(message);
        return true;
    }

    function rejectPendingCommand() {
        const message = root.pendingCommandMessage();
        if (!message) return false;
        root.rejectCommand(message);
        return true;
    }

    /**
     * The last thing you asked, for putting back in the box to reword. Interface
     * lines and tool output aren't yours and are skipped.
     */
    function lastUserMessage() {
        for (let i = root.messageIDs.length - 1; i >= 0; i--) {
            const message = root.messageByID[root.messageIDs[i]];
            if (message?.role === "user" && (message.visibleToUser ?? true)
                && (message.rawContent ?? "").length > 0) return message;
        }
        return null;
    }

    function lastAssistantMessage() {
        for (let i = root.messageIDs.length - 1; i >= 0; i--) {
            const message = root.messageByID[root.messageIDs[i]];
            if (message?.role === "assistant" && (message.visibleToUser ?? true)
                && (message.rawContent ?? "").length > 0) return message;
        }
        return null;
    }

    // ---- MCP server list ---------------------------------------------------

    /**
     * Add a server from one typed command line. Splitting on whitespace is the
     * shape people paste from a README (`npx -y @modelcontextprotocol/...`), and
     * anything needing real quoting can be edited in the config file.
     */
    function addMcpServer(name, commandLine) {
        const cleanName = (name ?? "").trim();
        const parts = (commandLine ?? "").trim().split(/\s+/).filter(p => p.length > 0);
        if (cleanName.length === 0 || parts.length === 0) return;
        const existing = (Config.options.ai.mcpServers ?? []).filter(server => server.name !== cleanName);
        Config.options.ai.mcpServers = [...existing, {
            "name": cleanName,
            "command": parts[0],
            "args": parts.slice(1),
            "env": {},
            "enabled": true
        }];
    }

    function removeMcpServer(name) {
        const remaining = (Config.options.ai.mcpServers ?? []).filter(server => server.name !== name);
        Config.options.ai.mcpServers = remaining;
    }

    // ---- favourites --------------------------------------------------------

    readonly property var favouriteModels: Persistent.states?.ai?.favouriteModels ?? []

    function isFavouriteModel(id) {
        return root.favouriteModels.indexOf(id) !== -1;
    }

    function toggleFavouriteModel(id) {
        if (!id || id.length === 0) return;
        const current = [...root.favouriteModels];
        const at = current.indexOf(id);
        if (at === -1) current.push(id);
        else current.splice(at, 1);
        root.savePersistentState("favouriteModels", current);
    }

    /**
     * Which company's model this is, for grouping in the picker.
     *
     * Order matters. Grouping started from "needs no key, therefore local",
     * which put Claude Code under Local — it runs a CLI on this machine but the
     * models are Anthropic's and the inference is not local at all. Not needing
     * a key and running locally are separate facts about a model, and only the
     * endpoint speaks to the second one.
     */
    function providerOfModel(id) {
        const model = root.models[id];
        if (!model) return Translation.tr("Other");
        if (model.api_format === "claude-code") return "Claude Code";

        const names = {
            "gemini": "Google Gemini",
            "anthropic": "Anthropic",
            "openai": "OpenAI",
            "openrouter": "OpenRouter",
            "mistral": "Mistral"
        };
        if ((model.key_id ?? "").length > 0) return names[model.key_id] ?? model.key_id;

        const endpoint = model.endpoint ?? "";
        if (endpoint.indexOf("localhost") !== -1 || endpoint.indexOf("127.0.0.1") !== -1
            || endpoint.indexOf("://0.0.0.0") !== -1) {
            return Translation.tr("Local");
        }
        return Translation.tr("Other");
    }

    function savePersistentState(key, value) {
        if (!Persistent.states || !Persistent.states.ai) return;
        Persistent.states.ai[key] = value;
    }
}
