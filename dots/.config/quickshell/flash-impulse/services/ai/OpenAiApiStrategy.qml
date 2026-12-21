import QtQuick

ApiStrategy {
    id: root

    property bool isReasoning: false
    
    function buildEndpoint(model: AiModel): string {
        return model.endpoint;
    }

    function buildRequestData(model: AiModel, messages, systemPrompt: string, temperature: real, tools: list<var>, filePath: string) {
        let baseData = {
            "model": model.model,
            "messages": [
                {role: "system", content: systemPrompt},
                ...messages.map((message, i) => {
                    // Tool result message — must use role "tool" with tool_call_id
                    if (message.role === "user" && message.functionName && message.functionName.length > 0) {
                        let toolCallId = null;
                        const prev = i > 0 ? messages[i - 1] : null;
                        if (prev?.functionCall?.id) {
                            toolCallId = prev.functionCall.id;
                        } else if (prev?.functionName) {
                            // Mirror the synthetic ID generated for the assistant tool_call below
                            toolCallId = "call_" + prev.functionName + "_" + (i - 1);
                        }
                        if (toolCallId) {
                            return {
                                "role": "tool",
                                "tool_call_id": toolCallId,
                                "content": message.functionResponse || ""
                            };
                        }
                        // Fallback when there's no preceding assistant tool call: send as plain user text
                        return {
                            "role": "user",
                            "content": `[[ Output of ${message.functionName} ]]:\n${message.functionResponse || ""}`
                        };
                    }
                    // Assistant tool call message — emit tool_calls structure
                    if (message.role === "assistant" && message.functionName && message.functionName.length > 0) {
                        const textOnly = message.rawContent ? message.rawContent.split("\n\n[[ Function:")[0] : "";
                        // Synthetic IDs include `i` to stay unique when the same tool is called twice.
                        const result = {
                            "role": "assistant",
                            "tool_calls": [{
                                "id": message.functionCall?.id || ("call_" + message.functionName + "_" + i),
                                "type": "function",
                                "function": {
                                    "name": message.functionName,
                                    "arguments": JSON.stringify(message.functionCall?.args || {})
                                }
                            }]
                        };
                        if (textOnly && textOnly.trim().length > 0) result["content"] = textOnly;
                        if (model.useBearer && /^deepseek-/i.test(model.model) && message.reasoning)
                            result.reasoning_content = message.reasoning;
                        return result;
                    }
                    // Image attached via base64
                    if (message.role === "user" && message.fileBase64 && message.fileBase64.length > 0) {
                        const mediaType = message.fileMimeType || "image/png";
                        if (mediaType.startsWith("image/")) {
                            return {
                                "role": message.role,
                                "content": [
                                    {
                                        "type": "image_url",
                                        "image_url": {
                                            "url": "data:" + mediaType + ";base64," + message.fileBase64
                                        }
                                    },
                                    {
                                        "type": "text",
                                        "text": message.rawContent || "Describe this image."
                                    }
                                ]
                            };
                        } else {
                            // Non-image: decode base64 at request-build time isn't trivial,
                            // so we rely on fileTextContent pre-populated by parseResponseLine
                            const fileName = message.localFilePath ? message.localFilePath.split("/").pop() : "attached file";
                            return {
                                "role": message.role,
                                "content": [
                                    {
                                        "type": "text",
                                        "text": "[File: " + fileName + " (" + mediaType + ")]\n" + (message.fileTextContent || message.rawContent || "")
                                    }
                                ]
                            };
                        }
                    }
                    // Text file attached (non-image, content extracted by shell)
                    if (message.role === "user" && message.fileTextContent && message.fileTextContent.length > 0) {
                        const fileName = message.localFilePath ? message.localFilePath.split("/").pop() : "file";
                        return {
                            "role": message.role,
                            "content": "[Attached file: " + fileName + "]\n```\n" + message.fileTextContent + "\n```\n" + (message.rawContent || "")
                        };
                    }
                    return {
                        "role": message.role,
                        "content": message.rawContent,
                    }
                }),
            ],
            "stream": true,
            "temperature": temperature,
        };
        // Only include tools when non-empty — many APIs error on empty array
        if (tools && tools.length > 0) {
            baseData["tools"] = tools;
        }
        return model.extraParams ? Object.assign({}, baseData, model.extraParams) : baseData;
    }



    // Accumulate streamed tool call fragments
    property string _toolCallName: ""
    property string _toolCallArgs: ""
    property string _toolCallId: ""
    property bool _badTool: false

    function parseResponseLine(line, message) {
        let cleanData = line.trim();
        if (cleanData.startsWith("data:")) {
            cleanData = cleanData.slice(5).trim();
        }

        if (!cleanData || cleanData.startsWith(":")) return {};
        if (cleanData === "[DONE]") {
            return { finished: true };
        }

        try {
            const dataJson = JSON.parse(cleanData);

            // Handle inlineFile from buildScriptFileSetup (images)
            if (dataJson.inlineFile) {
                message.fileBase64 = dataJson.inlineFile.data;
                message.fileMimeType = dataJson.inlineFile.mimeType;
                return {};
            }

            // Handle textFile from buildScriptFileSetup (non-image files)
            if (dataJson.textFile) {
                message.fileTextContent = dataJson.textFile.content;
                message.fileMimeType = dataJson.textFile.mimeType;
                if (dataJson.textFile.name) message.localFilePath = dataJson.textFile.name;
                return {};
            }

            // Error response handling
            if (dataJson.error) {
                const errorMsg = "**Error**: " + (dataJson.error.message || JSON.stringify(dataJson.error));
                message.rawContent += errorMsg;
                message.content += errorMsg;
                return { finished: true, error: true };
            }

            const delta = dataJson.choices?.[0]?.delta;
            const finishReason = dataJson.choices?.[0]?.finish_reason;

            // Never combine fragments from different tools. Dispatch happens
            // after a clean end of the whole HTTP response in Ai.qml.
            const calls = delta?.tool_calls ?? (delta?.function_call ? [{"function": delta.function_call}] : [])
            for (const tc of calls) {
                const fn = tc["function"]
                if ((tc.index ?? 0) !== 0 || (tc.id && _toolCallId && tc.id !== _toolCallId)
                        || (fn?.name && _toolCallName && fn.name !== _toolCallName)
                        || (fn?.arguments !== undefined && typeof fn.arguments !== "string")
                        || calls.length > 1) _badTool = true
                if (tc.id) _toolCallId = tc.id
                if (fn?.name) _toolCallName = fn.name
                if (fn?.arguments) _toolCallArgs += fn.arguments
            }
            const result = {}
            if (finishReason === "tool_calls" || finishReason === "function_call") {
                let args
                try { args = JSON.parse(_toolCallArgs) } catch (e) { _badTool = true }
                if (!_toolCallName || !args || typeof args !== "object" || Array.isArray(args)) _badTool = true
                if (!_badTool) result.functionCall = {name: _toolCallName, args, id: _toolCallId}
                result.finished = true
                _toolCallName = ""
                _toolCallArgs = ""
                _toolCallId = ""
            }

            let newContent = "";
            const responseContent = delta?.content || dataJson.message?.content;
            // Reasoning-capable endpoints stream thoughts in their own delta field;
            // the field name differs between OpenAI-compatible servers.
            const responseReasoning = delta?.reasoning || delta?.reasoning_content;
            if (responseReasoning && responseReasoning.length > 0) {
                root.isReasoning = true;
                root.appendReasoning(message, responseReasoning, false);
            }
            if (responseContent && responseContent.length > 0) {
                if (root.isReasoning) {
                    root.isReasoning = false;
                    root.endReasoning(message);
                }
                newContent = responseContent;
            }

            // Write to rawContent only; flush timer syncs to content
            message.rawContent += newContent;

            if (dataJson.usage) {
                const usage = dataJson.usage
                message.reasoningTokens = usage.completion_tokens_details?.reasoning_tokens ?? 0
                result.tokenUsage = {
                    input: usage.prompt_tokens ?? -1,
                    output: usage.completion_tokens ?? -1,
                    total: usage.total_tokens ?? -1,
                    cacheRead: usage.prompt_tokens_details?.cached_tokens ?? 0
                }
            }
            if (finishReason === "stop" || dataJson.done) result.finished = true
            return result
        } catch (e) {
            // Ignore SSE control fields. A malformed JSON data event can
            // contain a missing tool fragment and invalidates the entire call.
            if (cleanData.startsWith("{") || line.trim().startsWith("data:")) _badTool = true
            return {}
        }
    }

    function onRequestFinished(message) {
        return {invalidTool: _badTool || !!_toolCallName || !!_toolCallArgs || !!_toolCallId}
    }

    function reset() {
        _badTool = false
        isReasoning = false;
        _toolCallName = "";
        _toolCallArgs = "";
        _toolCallId = "";
    }

    function finalizeScriptContent(content) {
        return content;
    }
}
