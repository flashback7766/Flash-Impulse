import QtQuick
import qs.services

ApiStrategy {
    id: root

    property string buffer: ""
    // Whether the request being built referenced the server-side head cache.
    // Read back by the caller when a 404 arrives: a cache reference the
    // server no longer knows is worth one silent rebuild, not an error bubble.
    property bool cacheWasReferenced: false
    property var pendingFunctionCalls: []
    property var accumulatedCallParts: []
    property bool sawFunctionCall: false
    property bool invalidToolSeen: false
    
    function buildEndpoint(model: AiModel): string {
        return model.endpoint;
    }

    function buildRequestData(model: AiModel, messages, systemPrompt: string, temperature: real, tools: list<var>, filePath: string) {
        console.log("[AI] Gemini Request Start: " + model.model);
        // Google Search grounding is mutually exclusive with function calling, so the
        // function-call/result branches below are skipped entirely when search is on.
        const usingSearch = tools && tools.length > 0 && tools[0]?.google_search !== undefined;
        let nativeIds = []
        let contents = messages.map(message => {
            const geminiApiRoleName = (message.role === "assistant" || message.role === "model")
                ? "model"
                : ((message.role === "tool" || message.role === "function") ? "user" : message.role);
            const hasFunctionCalls = Array.isArray(message.functionCalls) && message.functionCalls.length > 0;
            const hasLegacyFunctionCall = message.functionCall != undefined && message.functionName && message.functionName.length > 0;
            const hasFunctionCallParts = Array.isArray(message.functionCallParts) && message.functionCallParts.length > 0;
            if (!usingSearch && (hasFunctionCalls || hasLegacyFunctionCall || hasFunctionCallParts)) {
                // Use saved parts (includes thoughtSignature and native IDs from API response)
                nativeIds = hasFunctionCallParts
                    ? message.functionCallParts.filter(p => p.functionCall).map(p => p.functionCall.id || "") : []
                if (hasFunctionCallParts) {
                    return {
                        "role": geminiApiRoleName,
                        "parts": message.functionCallParts.slice()
                    };
                }
                if (hasFunctionCalls) {
                    return {
                        "role": geminiApiRoleName,
                        "parts": message.functionCalls.map(fc => {
                            const callObj = { "name": fc.name, "args": fc.args ?? {} };
                            if (fc.id && String(fc.id).length > 0) callObj.id = String(fc.id);
                            return { functionCall: callObj };
                        })
                    };
                }
                const legacyCall = { "name": message.functionName, "args": message.functionCall?.args ?? {} };
                const legacyId = message.functionCall?.id || message.toolCallId || "";
                if (legacyId && String(legacyId).length > 0) legacyCall.id = String(legacyId);
                return {
                    "role": geminiApiRoleName,
                    "parts": [{ functionCall: legacyCall }]
                };
            }
            if (!usingSearch && message.functionResponse != undefined && message.functionName && message.functionName.length > 0) {
                const responseObj = {
                    "name": message.functionName,
                    "response": { "content": message.functionResponse }
                };
                const id = nativeIds.length ? nativeIds.shift() : message.toolCallId
                if (id) responseObj.id = id
                return {
                    "role": geminiApiRoleName,
                    "parts": [{ functionResponse: responseObj }]
                };
            }
            return {
                "role": geminiApiRoleName,
                "parts": [
                    { text: message.rawContent || " " },
                    // Inline binary data (images, etc)
                    ...(message.fileBase64 && message.fileBase64.length > 0 ? [{
                        "inline_data": {
                            "mime_type": message.fileMimeType,
                            "data": message.fileBase64
                        }
                    }] : []),
                    // File URI (uploaded via File API)
                    ...(message.fileUri && message.fileUri.length > 0 ? [{ 
                        "file_data": {
                            "mime_type": message.fileMimeType,
                            "file_uri": message.fileUri
                        }
                    }] : []),
                    // Text file content (non-image files read as text)
                    ...(message.fileTextContent && message.fileTextContent.length > 0 ? [{
                        "text": "[Attached file: " + (message.localFilePath ? message.localFilePath.split("/").pop() : "file") + " (" + (message.fileMimeType || "text") + ")]\n```\n" + message.fileTextContent + "\n```"
                    }] : [])
                ]
            }
        })
        
        let generationConfig = {
            "temperature": temperature,
            "topP": 0.95,
            "topK": 40,
            "maxOutputTokens": 8192,
        };

        // Gemini requires alternating roles (user, model, user, model).
        let alternatingContents = [];
        if (contents.length > 0) {
            let lastRole = "";
            for (let i = 0; i < contents.length; i++) {
                if (contents[i].role === lastRole && alternatingContents.length > 0) {
                    alternatingContents[alternatingContents.length - 1].parts = 
                        alternatingContents[alternatingContents.length - 1].parts.concat(contents[i].parts);
                } else {
                    alternatingContents.push(contents[i]);
                    lastRole = contents[i].role;
                }
            }
        }

        const requestData = {
            "contents": alternatingContents,
            "generationConfig": generationConfig
        };

        if (systemPrompt && systemPrompt.length > 0) {
            requestData.system_instruction = { "parts": [{ "text": systemPrompt }] };
        }

        if (tools && tools.length > 0) {
            requestData.tools = tools;
        }

        // The server-side head cache (system instruction + tools, cached
        // explicitly by the caller) rides on the request like any other field
        // — and then those two fields must go, because the API rejects a
        // request that repeats them beside a cache reference. The reference
        // applies only while the head still matches the fingerprint it was
        // cached from: the summarizer passes a system prompt of its own and
        // must not inherit the chat's cached one. A stale reference is
        // reported back as cacheMiss so the caller rebuilds and retries.
        if (Ai.promptCaching && model.cachedContentName && model.cachedUntil > Date.now()
                && model.cachedContentKey === Ai.headFingerprint(model, systemPrompt, tools)) {
            requestData.cachedContent = model.cachedContentName;
            delete requestData.system_instruction;
            delete requestData.tools;
            root.cacheWasReferenced = true;
        } else {
            root.cacheWasReferenced = false;
        }

        print("[AI] Gemini Request: " + alternatingContents.length + " messages");
        return model.extraParams ? Object.assign({}, requestData, model.extraParams) : requestData;
    }


    function parseResponseLine(line, message) {
        let cleanLine = line.trim();
        if (cleanLine.length === 0) return {};

        // Accumulate line to buffer
        buffer += cleanLine;

        // Try to parse what we have.
        return parseBuffer(message, true);
    }

    /**
     * Find the first complete top-level JSON object inside `text`. Returns
     * { object: parsed-or-null, end: index-past-its-closing-brace, broken: bool }.
     * Skips leading array tokens / commas / whitespace. `broken` means the input
     * starts with `{` but the matching `}` hasn't arrived yet (caller should keep
     * accumulating).
     */
    function _firstJsonObject(text) {
        let i = 0;
        const n = text.length;
        while (i < n) {
            const c = text[i];
            if (c === ' ' || c === '\n' || c === '\r' || c === '\t' || c === ',' || c === '[' || c === ']') { i++; continue; }
            break;
        }
        if (i >= n) return { object: null, end: i, broken: false };
        if (text[i] !== '{') {
            // Junk we don't recognise — drop one char and keep looking
            return { object: null, end: i + 1, broken: false };
        }
        const start = i;
        let depth = 0;
        let inString = false;
        let escaped = false;
        for (; i < n; i++) {
            const ch = text[i];
            if (escaped) { escaped = false; continue; }
            if (ch === '\\') { escaped = true; continue; }
            if (ch === '"') { inString = !inString; continue; }
            if (inString) continue;
            if (ch === '{') depth++;
            else if (ch === '}') {
                depth--;
                if (depth === 0) { i++; break; }
            }
        }
        if (depth !== 0) return { object: null, end: start, broken: true };
        const slice = text.slice(start, i);
        try {
            return { object: JSON.parse(slice), end: i, broken: false };
        } catch (e) {
            // Malformed — skip past it and report so callers can flag invalid tool payloads
            return { object: null, end: i, broken: false, malformed: true, raw: slice };
        }
    }

    function parseBuffer(message, isPartial = false) {
        if (buffer.length === 0) return {};

        // Drain every complete top-level object. Combine their effects so a single
        // call to parseResponseLine handling N objects still reports the strongest
        // signal back to Ai.qml (functionCalls > finished > tokenUsage > content).
        let combined = {};
        let progressed = true;
        while (progressed) {
            progressed = false;
            const found = _firstJsonObject(buffer);
            if (found.broken) {
                // Wait for more bytes while streaming; flag truncated tool payloads on EOF
                buffer = buffer.slice(found.end);
                if (!isPartial) {
                    const remaining = buffer;
                    buffer = "";
                    if (sawFunctionCall || remaining.indexOf("functionCall") !== -1) {
                        _markInvalidTool(message);
                        combined = _mergeResult(combined, { invalidTool: true });
                    }
                }
                break;
            }
            if (found.end > 0) {
                const dataJson = found.object;
                buffer = buffer.slice(found.end);
                progressed = true;
                if (found.malformed && (sawFunctionCall || (found.raw && found.raw.indexOf("functionCall") !== -1))) {
                    _markInvalidTool(message);
                    combined = _mergeResult(combined, { invalidTool: true });
                } else if (dataJson) {
                    const r = _processJsonObject(dataJson, message);
                    combined = _mergeResult(combined, r);
                }
            }
        }
        return combined;
    }

    function _mergeResult(a, b) {
        if (!b) return a;
        const out = Object.assign({}, a);
        if (b.invalidTool || a.invalidTool) {
            out.invalidTool = true;
            delete out.functionCalls;
        } else if (Array.isArray(b.functionCalls) && b.functionCalls.length > 0) {
            out.functionCalls = Array.isArray(a.functionCalls)
                ? a.functionCalls.concat(b.functionCalls)
                : b.functionCalls.slice();
        }
        if (b.tokenUsage) out.tokenUsage = b.tokenUsage;
        if (b.errorCode !== undefined) out.errorCode = b.errorCode;
        if (b.errorMessage !== undefined) out.errorMessage = b.errorMessage;
        // `finished` is sticky — once any object reports it we stay finished
        if (b.cacheMiss) out.cacheMiss = true;
        if (b.retryDelay !== undefined) out.retryDelay = b.retryDelay;
        if (b.finished) out.finished = true;
        return out;
    }

    function _markInvalidTool(message) {
        invalidToolSeen = true;
        pendingFunctionCalls = [];
        accumulatedCallParts = [];
        if (message) {
            message.functionCallParts = [];
            message.pendingThoughtSignature = "";
        }
    }

    function _validateFunctionCall(fc) {
        if (!fc || typeof fc !== "object" || Array.isArray(fc)) return null;
        if (typeof fc.name !== "string" || fc.name.trim().length === 0) return null;
        let args = {};
        if (fc.args !== undefined) {
            if (fc.args === null || typeof fc.args !== "object" || Array.isArray(fc.args)) return null;
            args = fc.args;
        }
        let callId = "";
        if (fc.id !== undefined && fc.id !== null) {
            if (typeof fc.id !== "string") return null;
            callId = fc.id;
        }
        return { id: callId, name: fc.name, args: args };
    }

    function _extractTokenUsage(usageMetadata) {
        if (!usageMetadata) return null;
        return {
            input: usageMetadata.promptTokenCount ?? -1,
            output: usageMetadata.candidatesTokenCount ?? -1,
            total: usageMetadata.totalTokenCount ?? -1,
            reasoningTokens: usageMetadata.thoughtsTokenCount ?? 0,
            cacheRead: usageMetadata.cachedContentTokenCount ?? 0,
        };
    }

    function _processJsonObject(dataJson, message) {
        let finished = false;
        try {

            // Uploaded file (legacy File API)
            if (dataJson.uploadedFile) {
                message.fileUri = dataJson.uploadedFile.uri;
                message.fileMimeType = dataJson.uploadedFile.mimeType;
                return ({})
            }

            // Inline file (base64 approach for images)
            if (dataJson.inlineFile) {
                message.fileBase64 = dataJson.inlineFile.data;
                message.fileMimeType = dataJson.inlineFile.mimeType;
                return ({});
            }

            // Text file (non-image content extracted by shell)
            if (dataJson.textFile) {
                message.fileTextContent = dataJson.textFile.content;
                message.fileMimeType = dataJson.textFile.mimeType;
                if (dataJson.textFile.name) message.localFilePath = dataJson.textFile.name;
                return ({});
            }

            // Error response handling
            if (dataJson.error) {
                // A 429 from a free-tier model is a "wait", not a failure: the
                // error carries the server's own wait under a RetryInfo entry
                // in details[] ("23s"). It is handed back here instead of
                // being painted into the message, because the retry that
                // follows replaces the turn wholesale — an error paragraph
                // written now would sit above the real answer.
                let retryDelay = -1;
                if (dataJson.error.code === 429 && Array.isArray(dataJson.error.details)) {
                    for (let i = 0; i < dataJson.error.details.length; i++) {
                        const d = dataJson.error.details[i];
                        if (d && typeof d["@type"] === "string" && d["@type"].endsWith("RetryInfo") && typeof d.retryDelay === "string") {
                            const secs = parseFloat(d.retryDelay);
                            if (!isNaN(secs) && secs >= 0) retryDelay = secs;
                        }
                    }
                }
                pendingFunctionCalls = [];
                if (dataJson.error.code === 429) {
                    return { finished: true, errorCode: 429, retryDelay: retryDelay, errorMessage: dataJson.error.message };
                }
                if (dataJson.error.code === 404 && root.cacheWasReferenced) {
                    return { finished: true, errorCode: 404, cacheMiss: true, errorMessage: dataJson.error.message };
                }
                const errorMsg = `**Error ${dataJson.error.code}**: ${dataJson.error.message}`;
                message.rawContent += errorMsg;
                return { finished: true, errorCode: dataJson.error.code };
            }

            // Usage metadata can arrive in a chunk on its own (no candidates) — extract first
            // so the final cost/speed numbers aren't dropped.
            const usageMetadata = dataJson.usageMetadata;
            // Thinking budget spent on this turn — shown in the reasoning header.
            if (usageMetadata?.thoughtsTokenCount > 0) {
                message.reasoningTokens = usageMetadata.thoughtsTokenCount;
            }

            const tokenUsage = _extractTokenUsage(usageMetadata);

            // No candidates?
            if (!dataJson.candidates || dataJson.candidates.length === 0) {
                return tokenUsage ? { tokenUsage: tokenUsage } : {};
            }

            // Finished? Any non-empty finishReason means the model is done with
            // this turn (STOP for normal completion, plus SAFETY/MAX_TOKENS/etc).
            const candidate = dataJson.candidates[0];
            const finishReason = candidate?.finishReason || "";
            if (finishReason) {
                finished = true;
            }

            const parts = candidate?.content?.parts;
            const chunkCalls = [];
            const chunkCallParts = [];
            let chunkInvalidTool = (finishReason === "MALFORMED_FUNCTION_CALL"
                || finishReason === "UNEXPECTED_TOOL_CALL");

            // Process parts sequentially so reasoning, text, thought signatures,
            // and parallel functionCall parts preserve declaration order.
            if (Array.isArray(parts) && parts.length > 0) {
                for (let i = 0; i < parts.length; i++) {
                    const part = parts[i];
                    if (!part) continue;

                    const hasFunctionCallProp = Object.prototype.hasOwnProperty.call(part, "functionCall")
                        && part.functionCall !== undefined;
                    const partSig = part.thoughtSignature || part.thought_signature || "";

                    // The signature can land on any part of the turn — commonly a
                    // thought part several chunks before the functionCall itself
                    // arrives, since streaming delivers each part the moment it's
                    // ready rather than buffering the whole turn. Remembered here so
                    // it can be grafted onto the next functionCall part that lacks one.
                    if (!hasFunctionCallProp && partSig) {
                        message.pendingThoughtSignature = partSig;
                    }

                    // A reasoning part is the same shape as a text part, flagged with
                    // `thought: true` — so the flag has to be checked before the text is
                    // taken as answer content, or thoughts land in the reply.
                    const text = part.text || "";
                    if (part.thought === true) {
                        root.appendReasoning(message, text, true);
                    } else if (typeof part.thought === "string" && part.thought.length > 0) {
                        // Older shape: the thought itself carried the text.
                        root.appendReasoning(message, part.thought, true);
                    } else if (text && text.length > 0) {
                        root.endReasoning(message);
                        message.rawContent += text;
                    }

                    if (hasFunctionCallProp) {
                        sawFunctionCall = true;
                        root.endReasoning(message);
                        const validated = _validateFunctionCall(part.functionCall);
                        if (!validated) {
                            chunkInvalidTool = true;
                        } else {
                            let replayPart = Object.assign({}, part);
                            replayPart.functionCall = Object.assign({}, part.functionCall, { args: validated.args });
                            if (!partSig && message.pendingThoughtSignature) {
                                replayPart.thoughtSignature = message.pendingThoughtSignature;
                                message.pendingThoughtSignature = "";
                            } else if (partSig) {
                                message.pendingThoughtSignature = "";
                            }
                            chunkCalls.push(validated);
                            chunkCallParts.push(replayPart);
                        }
                    }
                }
            }

            if (finished && finishReason !== "STOP" && sawFunctionCall) {
                chunkInvalidTool = true;
            }

            const result = {};
            if (tokenUsage) result.tokenUsage = tokenUsage;
            if (finished) result.finished = true;

            if (chunkInvalidTool || invalidToolSeen || accumulatedCallParts.length + chunkCalls.length > 32) {
                _markInvalidTool(message);
                result.invalidTool = true;
                return result;
            }

            if (chunkCalls.length > 0) {
                pendingFunctionCalls = pendingFunctionCalls.concat(chunkCalls);
                accumulatedCallParts = accumulatedCallParts.concat(chunkCallParts);
                message.functionCallParts = accumulatedCallParts.slice();
            }

            if (finished && pendingFunctionCalls.length > 0) {
                result.functionCalls = pendingFunctionCalls.slice();
                pendingFunctionCalls = [];
            }

            return result;

        } catch (e) {
            _markInvalidTool(message)
            console.warn("[AI] Gemini: malformed response event")
        }
        return invalidToolSeen ? { invalidTool: true, finished: finished } : { finished: finished };
    }

    function onRequestFinished(message) {
        let result = parseBuffer(message, false);
        if (invalidToolSeen) {
            _markInvalidTool(message);
            result = _mergeResult(result, { invalidTool: true });
        } else if (pendingFunctionCalls.length > 0) {
            _markInvalidTool(message)
            result = _mergeResult(result, {invalidTool: true})
        }
        accumulatedCallParts = [];
        sawFunctionCall = false;
        invalidToolSeen = false;
        return result;
    }
    
    function reset() {
        buffer = "";
        pendingFunctionCalls = [];
        accumulatedCallParts = [];
        sawFunctionCall = false;
        invalidToolSeen = false;
    }


    // Attachments are encoded before the request is built and travel in the
    // payload like any other field, so there is nothing left to splice into the
    // script — which also means the payload no longer has to be quoted in a way
    // that lets a shell variable through it.
    function finalizeScriptContent(scriptContent: string): string {
        return scriptContent;
    }
}
