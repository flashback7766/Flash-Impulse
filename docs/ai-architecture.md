# Assistant architecture

[User guide](../AI_SIDEBAR.md) · [Русский](ru/assistant.md) · [IPC](ipc.md#assistant) · [Contributing](../.github/CONTRIBUTING.md)

The [sidebar](../dots/.config/quickshell/flash-impulse/modules/ii/sidebarLeft/AiChat.qml)
owns the composer and slash commands. [Ai.qml](../dots/.config/quickshell/flash-impulse/services/Ai.qml)
coordinates [provider adapters](../dots/.config/quickshell/flash-impulse/services/ai),
[local helpers](../dots/.config/quickshell/flash-impulse/scripts/ai) and the
conversation. The `ai` IPC handler lives in this service. An instance can lack
the handler until the service is first loaded.

## Connecting a provider

Press **Super+A**, then **Ctrl+M → Providers**. Pick a preset or **Custom provider**,
choose the API format and enter the server address. Use HTTPS for remote accounts.
The local-only privacy setting restricts model addresses to loopback.

**Load models** requests the catalogue when you ask for it. Select multiple entries
or paste an exact ID for a server without a list endpoint. The first selection becomes
active. Use **…** on a model to edit its display name, copy its API ID or select
a supported reasoning level. Clear the name to use the provider's label or a formatted
ID again. The model and provider filters share the same search box.

* [ModelCatalog.qml](../dots/.config/quickshell/flash-impulse/services/ai/ModelCatalog.qml) combines saved profiles, fallback models, legacy
  entries and installed local backends. It constructs objects for selected models.
  Raw API IDs are case-sensitive and scoped to the provider.
* [providerProfiles.js](../dots/.config/quickshell/flash-impulse/services/ai/providerProfiles.js) resolves endpoints, protocols, effort and compatibility
  with older chat IDs. `prettyNames.js` only affects labels.
* [provider_catalog.py](../dots/.config/quickshell/flash-impulse/scripts/ai/provider_catalog.py) receives the request on stdin. It handles paging,
  response limits, errors and server capabilities. It refuses redirects.
  For OpenCode Go, the [model list](https://opencode.ai/docs/console/api/models/)
  determines the [inference format](https://opencode.ai/docs/console/api/inference/)
  per model. The chat list excludes embedding and decision models.
* Profile settings live in `ai.providers` and aliases in `ai.modelNames`.
  `KeyringStorage` stores credentials in the system keyring. A different base URL
  or protocol uses a separate key slot. A custom slot is cleared on provider removal.
  Built-in key slots can also be used by legacy models.
* **Save key without changing models** updates an existing profile. The Secret
  Service bridge uses a stable record ID across languages. With PyGObject and
  libsecret it merges older records per slot on read and writes the new record
  on an explicit change. A locked keyring or a failed save leaves pending edits
  in memory. Unlock it and select **Retry** before reloading the shell.

## State and credentials

- [ChatStore.qml](../dots/.config/quickshell/flash-impulse/services/ai/ChatStore.qml) stores
  `chat_ID.json` files in `~/.local/state/quickshell/user/ai/chats/` alongside
  a smaller `index.json` used by the history list. Treat both as private.
- [KeyringStorage.qml](../dots/.config/quickshell/flash-impulse/services/KeyringStorage.qml)
  queues changes and hands them to [storage.py](../dots/.config/quickshell/flash-impulse/scripts/keyring/storage.py).
  The stable Secret Service attributes are `application=flash-impulse` and
  `purpose=credentials-v1`. The installer CLI uses `service` and `provider`
  attributes for independent records. Its doctor report cannot diagnose a sidebar key.
- In a profile, `format` describes the selected server interface. An Ollama
  profile discovers models through `/api/tags` and uses the OpenAI-compatible
  chat path. Claude Code runs a local CLI with its own tools and authentication.

## Request lifecycle

1. `Ai.qml` builds the transcript and lists the tools offered for this request.
   Each strategy adapts history and attachments for its API. The five strategies
   cover Chat Completions, Responses, Gemini, Anthropic and Claude Code.
2. `AiRequest.qml` passes HTTP headers and JSON on stdin. Curl receives the
   credentials on a separate descriptor. Background Gemini helpers only run
   for the matching Google account.
3. Strategies stream text, reasoning and usage into the current message. Pricing
   is an estimate for known entries. The service waits for a complete response
   and a successful transport exit, then validates the entire tool list.
   A malformed call or an unavailable tool prevents the batch from starting.
4. [ToolBatch.qml](../dots/.config/quickshell/flash-impulse/services/ai/ToolBatch.qml) runs up to four independent reads at once. Writes, MCP calls and unclassified
   commands run in sequence. Results retain their call IDs and return in one
   request in declaration order. Each action keeps its own permission check.
   New messages wait for the final answer. Stop clears pending work.
5. The transcript groups the steps under one author. Three or more successful
   commands in a batch fold into a row. Expand it to inspect the output.
   OpenCode Go requests reuse an opaque `x-opencode-session` routing ID
   for the current chat. The URL check in `goSessionHeader` keeps that header
   scoped to the Go gateway.

## Local action review

**Shift+Tab** or **/mode** selects the permission mode. Claude Code runs its own
tools and implements its own permission mode. The optional CLI override in Settings
takes precedence. Other providers use the following sidebar controls.

| Mode | Behaviour |
|---|---|
| Plan | The sidebar offers no executable tools. |
| Default | Ask before every shell, file, setting or MCP action. |
| Auto | Evaluate locally. Run supported low-risk actions. Show a reason and wait for approval for other actions. |
| Yolo | Bypass review, including for destructive operations. Use with care. |

Select **/tool none** to disable provider function calls. With tools enabled,
web search, page retrieval and conversation memory are separate features.
Review limits apply to shell commands, file operations, configuration updates
and external MCP calls. A tool result can be sent to the selected provider.

`CommandSafety.qml` starts an isolated Python process on demand. Its protocol
uses newline-delimited JSON, request IDs and a mode check. A failed or unavailable
review leaves a manual decision. The timeout is 1.8 seconds. The worker exits
after ten idle seconds.

`command_guard.py` parses operators, arguments and paths without executing
the proposed command. A compact classifier scores intent and filename features.
The allowed command grammar also checks arguments, every pipeline stage,
private locations and side effects. Approved shell actions use a reconstructed
command with absolute executable paths, a bounded runtime and noninteractive
sudo for a small set of diagnostics. Unknown syntax, arbitrary writes and
privileged changes require review. The classifier is conservative and cannot
guarantee that every diagnostic or file is safe.

Auto checks up to 16 steps joined by `|`, `&&`, `||` or `;`. Each step can end
in `2>/dev/null` or `2>&1`. Redirecting to another file requires confirmation.
For example, `checkupdates 2>/dev/null || pacman -Qu 2>/dev/null` is a supported
query. The package metadata pipeline accepts `xargs -r pacman -Si` only after
`pacman -Qu | awk '{print $1}'`. The worker separates package names by newline
and ends option parsing before passing them to pacman.

Some models supply a placeholder home directory. If `/home/user` does not exist,
read, list and search tools can resolve `/home/user/.config/hypr` and
`/home/user/.config/quickshell` under the current home. The same path and
privacy checks still apply. Writes and arbitrary shell commands never use this
substitution.

Auto supports absolute brightness from 10 to 100%, output volume up to 80%,
muting output, selecting a power profile and a small set of bar settings.
The undo button on a setting card checks that the value has not since changed.
Process listings can be reduced to names. Common credential patterns are masked
in automatic diagnostic output. Unrecognised secrets can still appear in output.

### Temporary private reads

On a direct read of a small, eligible file such as `.env.local`, check the
model and destination shown on the approval card. Only enable repeat reads
if **every** secret in the requested text is expired, device-only or LAN-only
and the recipient is trusted. A local service address alone cannot establish this.
A remote model receives the text when you approve the read.

The grant covers one file version, tool, range, chat, recipient and mode.
A changed file needs approval again. Locking the screen, changing model or
mode, switching chat, or **Ctrl+, → Clear file permissions** clears the grants.
The file helper checks the opened file before and after reading. Each private
result is injected once into a request-only copy of the tool message.
Model responses may still repeat a value and be saved in chat history.
Ordinary approved reads are part of chat history.

`~/.local/share/flash-impulse/logs/command-audit.log` records review time,
action kind, verdict and reason. Older entries from earlier versions can
contain commands. New entries omit commands and paths.

## Tests and model maintenance

Only run [train_guard.py](../tests/train_guard.py) when intentionally
regenerating `command_weights.json`. Use `python3 tests/train_guard.py`
from the checkout root and review the resulting diff. The training data
is synthetic and versioned. No shell history or server is needed. Run
`python3 -m unittest discover -s tests` and the Node tests listed in
[CI](../.github/workflows/ci.yml). The policy tests treat example commands as data
and use temporary files and a local fixture for integration checks.
