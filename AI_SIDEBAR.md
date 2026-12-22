# AI sidebar

[Handbook](docs/README.md) · [Русский](docs/ru/assistant.md) · [Technical reference](docs/ai-architecture.md) · [IPC](docs/ipc.md#assistant)

The desktop works without an AI account. To try a model, open **Super+I → System → Privacy & policies → AI**. Choose **Local only** for a server running on this computer or **Yes** for hosted services. **No** disables the assistant. Local only accepts loopback addresses (`localhost`, `127.0.0.1` and `[::1]`). It does not isolate other programs or tools from the network.

## Connect a model

1. Press **Super+A → Ctrl+M → Providers**. Alternatively use **Settings → Services → AI → Manage providers**.
2. Choose a preset or **Custom provider**. Give it a name. Check the API format and base URL under **Connection settings**. Put the key in the dedicated field. Never put a key in the URL or chat.
3. **Load models** asks the server for a catalog. Select the models you want. If the server cannot list them, use **Enter model ID manually** or **Edit selected models**. Paste an exact, case-sensitive ID and press **+** or **Enter**.
4. **Save and use** makes the first selected model active. Verify the name above the composer. For a simple connection test, choose **Plan** and send a short message without attachments.

| Provider connection | Selected models |
| --- | --- |
| <img src="docs/screenshots/provider.png" width="340" alt="OpenCode Go provider editor with the API key field empty"> | <img src="docs/screenshots/models.png" width="340" alt="Example model catalog with multiple selections"> |

The screenshots use a demo profile. Available models depend on your server and account. Search by model or provider. Open **…** on a model to copy its API ID, change its display name or choose supported reasoning effort. Clear the display name to restore the provider name or a formatted ID. Renaming leaves the API ID intact.

## Which connection to use

| Choice | Configuration |
| --- | --- |
| OpenCode Go | Select the preset. It requires a key and uses `https://opencode.ai/inference/go/v1`. The shell selects the API format per model and supplies a routing header for the chat. |
| OpenAI, OpenRouter, Google Gemini, Anthropic, DeepSeek, Groq, Mistral | Use the matching preset and credentials for that service. API access and pricing depend on the account. |
| Ollama | Start the server with a model available. Default address `http://127.0.0.1:11434`. |
| LM Studio | Start its local server. Default base URL `http://127.0.0.1:1234/v1`. |
| llama.cpp | Start your server. Default base URL `http://127.0.0.1:8080/v1`. |
| Custom | Match the server's API. The editor offers OpenAI Chat Completions, Responses, Anthropic Messages, Gemini and Ollama. Include a version path such as `/v1` where required. Use HTTPS for remote servers. |
| Claude Code | Separate backend using the installed and authenticated `claude` CLI. It runs its own tools. A CLI permission override in **Services → AI** takes precedence. |

## Keys and disabled buttons

**Replace a key** by reopening the saved provider, entering the new value and choosing **Save key without changing models**. This action requires an existing model selection and the same credential slot. Changing the URL or API format can select a different slot.

| Symptom | Check |
| --- | --- |
| **Load models** and **Edit selected models** are gray | Fill the provider name, verify the URL and privacy policy, finish or cancel any request and supply a valid key when required. Remove embedded line breaks and non-ASCII characters. OpenCode Go always requires authentication. |
| The key seems lost after login | Unlock the system keyring and select **Retry keyring**. If changes are only in memory, retry **before** reloading the shell. Wait for the saved indication. |
| The installer reports a different key state | `./install.sh secrets` and `doctor` read separate CLI records. Use the provider editor for sidebar keys. `secrets get` prints a raw secret. Keep it out of logs. |
| OpenCode Go reports a missing session header | Update the [deployed shell](docs/installation.md#update), use the OpenCode Go preset and start a new chat. The header is generated automatically for Go endpoints. |
| Empty list or HTTP error | Check the base URL, API access and permissions. Add an exact supported model ID if the server has no list endpoint. |

## Permissions

Use **Shift+Tab** to cycle modes. Type `/mode` to inspect them or `/mode plan` to select one. The active mode is visible beside the model.

| Mode | Sidebar behavior |
| --- | --- |
| Plan | Offers no executable tools. Suitable for reading an explanation or reviewing a proposed command. |
| Default | Requests approval for each shell, file, settings or MCP action. |
| Auto | Reviews commands locally with a small classifier and rules. Supported low-risk actions can run automatically. Unfamiliar syntax, risky changes and failed checks wait for a decision. No second model account is needed. |
| Yolo | Skips review, including for destructive actions. |

**Enter can approve a pending request.** Read the command, paths and destination first. **Esc** rejects a waiting command. `/tool none` disables sidebar function calls. Claude Code has a separate permission system. For MCP, add only trusted local commands under **Services → AI → MCP servers**. Server processes communicate over standard input and output. Keep credentials out of the settings JSON.

> [!WARNING]
> A tool result or attachment may reach your selected provider. Local review cannot guarantee safe output. Only grant repeat access to a private file if the recipient is trusted and every secret in the requested text is expired, device-only or LAN-only. A local address alone cannot establish this. **Ctrl+, → Clear file permissions** revokes repeat grants. [Scope and retention](docs/ai-architecture.md#temporary-private-reads).

Up to four independent reads can run together. Writes and unclassified operations run sequentially. Tool calls and the final answer appear under one author. Expand a collapsed row for details. Messages entered during a response can queue until it finishes. **Stop** cancels pending work. It cannot undo completed operations.

## Keyboard and history

| Shortcut | Action |
| --- | --- |
| **Enter** · **Shift+Enter** | Send or approve · insert a new line |
| **Ctrl+M** · **Ctrl+1…9** | Model list · select by position |
| **Ctrl+K** · **Ctrl+Shift+O** | Chat history · new chat |
| **Ctrl+E** · **Ctrl+Shift+C** | Reword the last question · copy the last reply |
| **Ctrl+,** · **Ctrl+/** or **F1** | Assistant settings · shortcuts |
| **Ctrl+O** · **Ctrl+P** · **Ctrl+D** | Expand · pin · detach |

Type `/` for commands. Try `/style`, `/model`, `/chats`, `/stop` or `/export`. Chats live under `~/.local/state/quickshell/user/ai/chats/`. Markdown exports go to Downloads and can include reasoning, commands and output. Rename earlier exports with the same title to avoid replacement. Review files before sharing.

[Prompt sources](dots/.config/quickshell/flash-impulse/defaults/ai/README.md) · [Original design notes](https://github.com/flashback7766/Flash-Impulse/blob/4c2b7989aaf1a804f11ec41c786f3e864721e037/AI_SIDEBAR.md)
