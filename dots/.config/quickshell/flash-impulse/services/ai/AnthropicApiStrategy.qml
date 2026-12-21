import QtQuick
import qs.services

ApiStrategy {
    id: root

    property int inputTokens: 0
    property int cacheReadTokens: 0
    property int cacheWriteTokens: 0
    property var toolBlocks: ({})
    property string stopReason: ""
    property bool stopped: false
    property bool _newThinkingBlock: false

    function reset() {
        _newThinkingBlock = false;
        inputTokens = 0;
        cacheReadTokens = 0;
        cacheWriteTokens = 0;
        toolBlocks = ({})
        stopReason = ""
        stopped = false
    }

    function buildEndpoint(model) {
        return model.endpoint;
    }


    function buildRequestData(model, messages, systemPrompt, temperature, tools, pendingFilePath) {
        const anthropicMessages = [];

        for (let i = 0; i < messages.length; i++) {
            const msg = messages[i];
            if (msg.role !== "user" && msg.role !== "assistant") continue;

            let contentArray = [];

            // A parallel turn is one assistant message and one user
            // message containing every result, including failed operations.
            if (msg.role === "assistant" && msg.functionName) {
                const text = (msg.rawContent || "").split("\n\n[[ Function:")[0]
                if (text.trim()) contentArray.push({type: "text", text})
                const calls = msg.functionCalls?.length ? msg.functionCalls : [msg.functionCall]
                for (const call of calls) {
                    contentArray.push({type: "tool_use", id: call?.id || "toolu_" + i,
                        name: call?.name || msg.functionName, input: call?.args ?? {}})
                }
                anthropicMessages.push({role: "assistant", content: contentArray})
                continue
            }

            if (msg.role === "user" && msg.functionName) {
                const id = msg.toolCallId || messages[i - 1]?.functionCall?.id || "toolu_" + (i - 1)
                const result = {type: "tool_result", tool_use_id: id, content: msg.functionResponse || ""}
                const prev = anthropicMessages[anthropicMessages.length - 1]
                if (prev?.role === "user" && prev.content?.[0]?.type === "tool_result")
                    prev.content.push(result)
                else anthropicMessages.push({role: "user", content: [result]})
                continue
            }

            // 3. Regular messages
            const textContent = msg.rawContent || msg.content || "";
            
            if (msg.role === "user" && msg.fileBase64 && msg.fileBase64.length > 0) {
                const mediaType = msg.fileMimeType || "image/png";
                // Images go as image blocks; other types (text, pdf, code) go as text blocks
                if (mediaType.startsWith("image/")) {
                    contentArray.push({
                        "type": "image",
                        "source": { "type": "base64", "media_type": mediaType, "data": msg.fileBase64 }
                    });
                    contentArray.push({ "type": "text", "text": textContent || "Describe this image." });
                } else {
                    // Decode base64 to text and send as a text block
                    const fileName = msg.localFilePath ? msg.localFilePath.split("/").pop() : "attached file";
                    contentArray.push({ "type": "text", "text": "[Attached file: " + fileName + " (" + mediaType + ")]" });
                    contentArray.push({ "type": "text", "text": textContent || "Please analyze this file." });
                }
            } else if (msg.fileTextContent && msg.fileTextContent.length > 0) {
                const fileName = msg.localFilePath ? msg.localFilePath.split("/").pop() : "attached file";
                contentArray.push({ "type": "text", "text": "[Attached file: " + fileName + "]\n```\n" + msg.fileTextContent + "\n```" });
                contentArray.push({ "type": "text", "text": textContent || "Please analyze this file." });
            } else if (textContent.length > 0) {
                contentArray.push({ "type": "text", "text": textContent });
            }

            // Only add to the array if there is actual text or an image
            if (contentArray.length > 0) {
                anthropicMessages.push({ "role": msg.role, "content": contentArray });
            }
        }

        if (Ai.promptCaching && anthropicMessages.length >= 4) {
             // Cache the 4th message from the end (approx) to keep a large chunk cached.
             // Anthropic's cache_control must sit on a text/image/tool_result/tool_use block;
             // pin to the last text block when possible, otherwise the last block.
             const cacheIndex = anthropicMessages.length - 4;
             const msg = anthropicMessages[cacheIndex];
             if (Array.isArray(msg.content) && msg.content.length > 0) {
                 let target = -1;
                 for (let bi = msg.content.length - 1; bi >= 0; bi--) {
                     if (msg.content[bi]?.type === "text") { target = bi; break; }
                 }
                 if (target < 0) target = msg.content.length - 1;
                 msg.content[target].cache_control = {"type": "ephemeral"};
             }
        }

        const requestData = {
            "model": model.model,
            "max_tokens": 8192,
            "messages": anthropicMessages,
            "temperature": temperature,
            "stream": true
        };

        if (tools && tools.length > 0) {
            const cachedTools = JSON.parse(JSON.stringify(tools));
            if (Ai.promptCaching) {
                 // Add cache_control to the last tool to cache the whole toolset
                 cachedTools[cachedTools.length - 1].cache_control = {"type": "ephemeral"};
            }
            requestData["tools"] = cachedTools;
        }

        if (systemPrompt && systemPrompt.length > 0) {
            if (Ai.promptCaching) {
                requestData["system"] = [{
                    "type": "text",
                    "text": systemPrompt,
                    "cache_control": {"type": "ephemeral"}
                }];
            } else {
                requestData["system"] = systemPrompt;
            }
        }

        return requestData;
    }


    function finalizeScriptContent(content) {
        return content;
    }

    function parseResponseLine(data, message) {
        const cleanData = data.trim();

        if (cleanData.startsWith("event:") || cleanData.length === 0) return {};

        if (!cleanData.startsWith("data:")) {
            try {
                const errJson = JSON.parse(cleanData);
                if (errJson.inlineFile) {
                    message.fileBase64 = errJson.inlineFile.data;
                    message.fileMimeType = errJson.inlineFile.mimeType;
                    return {};
                }
                if (errJson.textFile) {
                    message.fileTextContent = errJson.textFile.content;
                    message.fileMimeType = errJson.textFile.mimeType;
                    if (errJson.textFile.name) message.localFilePath = errJson.textFile.name;
                    return {};
                }
                if (errJson.type === "error" || errJson.error) {
                    const errType = errJson.error?.type ?? "unknown_error";
                    const errMsg = errJson.error?.message ?? JSON.stringify(errJson);
                    message.rawContent += `**API Error** (${errType}): ${errMsg}`;
                    message.content += `**API Error** (${errType}): ${errMsg}`;
                    return { finished: true, error: true };
                }
            } catch(e) {
                // Unrecognised non-data line (e.g. HTTP header, keepalive). Skip silently.
                return {};
            }
            return {};
        }

        const jsonStr = cleanData.replace(/^data:\s*/, "").trim();
        if (jsonStr === "[DONE]" || jsonStr.length === 0) return {};

        let json;
        try {
            json = JSON.parse(jsonStr);
        } catch(e) { return {invalidTool: true}; }
        if (json.type === "error") {
            message.rawContent += json.error?.message || "API error"
            return {finished: true, error: true}
        }

        if (json.type === "message_start" && json.message?.usage) {
            root.inputTokens = json.message.usage.input_tokens ?? 0;
            root.cacheReadTokens = json.message.usage.cache_read_input_tokens ?? 0;
            root.cacheWriteTokens = json.message.usage.cache_creation_input_tokens ?? 0;
        }

        // Extended thinking. Each content block is one self-contained thought, so the
        // first delta of a block starts a new step and the rest append to it.
        if (json.type === "content_block_start" && json.content_block?.type === "thinking") {
            root._newThinkingBlock = true;
            root.appendReasoning(message, json.content_block.thinking ?? "", true);
            if ((json.content_block.thinking ?? "").length > 0) root._newThinkingBlock = false;
            return {};
        }

        if (json.type === "content_block_delta" && json.delta?.type === "thinking_delta") {
            root.appendReasoning(message, json.delta.thinking ?? "", root._newThinkingBlock);
            root._newThinkingBlock = false;
            return {};
        }

        // signature_delta carries the block's cryptographic signature, not text.
        if (json.type === "content_block_delta" && json.delta?.type === "signature_delta") {
            return {};
        }

        const index = json.index ?? 0
        if (json.type === "content_block_start" && json.content_block?.type === "tool_use") {
            if (stopped || !Number.isInteger(index) || index < 0 || toolBlocks[index]
                    || Object.keys(toolBlocks).length >= 32) return {invalidTool: true}
            const block = json.content_block
            if (typeof block.id !== "string" || !block.id || !block.name) return {invalidTool: true}
            root.endReasoning(message)
            toolBlocks[index] = {id: block.id, name: block.name, input: block.input, json: "", done: false}
            return {}
        }
        const block = toolBlocks[index]
        if (json.type === "content_block_delta" && json.delta?.type === "input_json_delta") {
            if (!block || block.done || typeof json.delta.partial_json !== "string"
                    || block.json.length + json.delta.partial_json.length > 1048576) return {invalidTool: true}
            block.json += json.delta.partial_json
            return {}
        }
        if (json.type === "content_block_stop" && block) {
            if (block.done) return {invalidTool: true}
            block.done = true
            try { block.args = block.json ? JSON.parse(block.json) : (block.input ?? {}) }
            catch (error) { return {invalidTool: true} }
            if (!block.args || typeof block.args !== "object" || Array.isArray(block.args)) return {invalidTool: true}
            return {}
        }

        if (json.type === "content_block_delta" && json.delta?.type === "text_delta") {
            root.endReasoning(message);
            message.rawContent += json.delta.text ?? "";
            return {};
        }

        if (json.type === "message_delta") {
            const outputTokens = json.usage?.output_tokens ?? 0;
            if (json.delta?.stop_reason) stopReason = json.delta.stop_reason
            return {
                tokenUsage: {
                    input: root.inputTokens,
                    output: outputTokens,
                    total: root.inputTokens + outputTokens,
                    cacheRead: root.cacheReadTokens,
                    cacheWrite: root.cacheWriteTokens
                }
            };
        }

        if (json.type === "message_stop") {
            if (stopped) return {invalidTool: true}
            stopped = true
            const blocks = Object.keys(toolBlocks).sort((a,b) => a - b).map(index => toolBlocks[index])
            if ((stopReason === "tool_use") !== !!blocks.length || blocks.some(b => !b.done))
                return {invalidTool: true}
            return {finished: true, functionCalls: blocks.map(b => ({name: b.name, id: b.id, args: b.args}))}
        }

        return {};
    }

    function onRequestFinished(message) {
        return {invalidTool: !stopped && (Object.keys(toolBlocks).length > 0 || stopReason === "tool_use")}
    }
}
