// Responses uses typed input items. Build them from the same history as Chat
// Completions so a conversation can change providers without losing its tools.
function toRequest(chat) {
    const data = {model: chat.model, stream: true, store: false, input: []}
    if (chat.temperature !== undefined) data.temperature = chat.temperature
    for (const msg of chat.messages) {
        if (msg.role === "system") {
            data.instructions = msg.content
        } else if (msg.role === "tool") {
            data.input.push({type: "function_call_output", call_id: msg.tool_call_id, output: String(msg.content)})
        } else {
            if (msg.content) {
                const content = typeof msg.content === "string" ? msg.content : msg.content.map(part =>
                    part.type === "image_url" ? {type: "input_image", image_url: part.image_url.url}
                        : {type: "input_text", text: part.text})
                data.input.push({role: msg.role, content})
            }
            for (const call of msg.tool_calls || []) {
                data.input.push({type: "function_call", call_id: call.id,
                    name: call.function.name, arguments: call.function.arguments})
            }
        }
    }
    if (chat.tools?.length) {
        data.parallel_tool_calls = true
        data.tools = chat.tools.map(tool => Object.assign({}, tool.function, {type: "function", strict: false}))
    }
    return data
}

function newStream() {
    return {
        done: false, emitted: false, invalid: false, invalidTool: false,
        calls: [], byId: Object.create(null), byCallId: Object.create(null),
    }
}

function finishStream(state) {
    if (state.done) return {}
    state.done = true
    return {finished: true, error: "The response stream ended before completion."}
}

function validStr(v) {
    return v === undefined || typeof v === "string"
}

function mergeCall(state, item, isDone) {
    if (state.calls.length > 32 || item?.arguments?.length > 1048576) {
        state.invalidTool = true
        return null
    }
    if (!item || typeof item !== "object" || !validStr(item.id) || !validStr(item.call_id)
            || !validStr(item.name) || !validStr(item.arguments) || !validStr(item.status)) {
        state.invalidTool = true
        return null
    }
    const id = item.id || "", callId = item.call_id || ""
    if (!id && !callId) { state.invalidTool = true; return null }
    const byId = id ? state.byId[id] : null
    const byCall = callId ? state.byCallId[callId] : null
    let rec = byId || byCall
    if (byId && byCall && byId !== byCall) {
        if (byId.callId || byCall.id
                || (byId.name && byCall.name && byId.name !== byCall.name)
                || ((byId.arguments || byId.argsDone) && (byCall.arguments || byCall.argsDone) && byId.arguments !== byCall.arguments)
                || (byId.status && byId.status !== "in_progress" && byCall.status && byCall.status !== "in_progress" && byId.status !== byCall.status)) {
            state.invalidTool = true
            return null
        }
        rec = byId
        rec.callId = byCall.callId
        rec.name = rec.name || byCall.name
        rec.arguments = rec.arguments || byCall.arguments
        rec.argsDone = rec.argsDone || byCall.argsDone
        rec.seenItem = rec.seenItem || byCall.seenItem
        if (!rec.status || rec.status === "in_progress") rec.status = byCall.status || rec.status
        state.byCallId[rec.callId] = rec
        state.calls = state.calls.filter(c => c !== byCall)
    } else if (!rec) {
        rec = {id, callId, name: "", arguments: "", argsDone: false, seenItem: false, status: ""}
        state.calls.push(rec)
    } else {
        if ((id && rec.id && rec.id !== id) || (callId && rec.callId && rec.callId !== callId)) {
            state.invalidTool = true
            return null
        }
        if (id) rec.id = id
        if (callId) rec.callId = callId
    }
    if (rec.id) state.byId[rec.id] = rec
    if (rec.callId) state.byCallId[rec.callId] = rec
    rec.seenItem = true
    if (item.name) {
        if (rec.name && rec.name !== item.name) { state.invalidTool = true; return null }
        rec.name = item.name
    }
    if (item.arguments) {
        if ((rec.arguments || rec.argsDone) && rec.arguments !== item.arguments) {
            state.invalidTool = true
            return null
        }
        rec.arguments = item.arguments
        if (isDone) rec.argsDone = true
    } else if (isDone && item.arguments === "" && rec.arguments) {
        state.invalidTool = true
        return null
    }
    if (item.status) {
        if (rec.status && rec.status !== "in_progress" && rec.status !== item.status) {
            state.invalidTool = true
            return null
        }
        rec.status = item.status
    } else if (isDone && rec.status === "in_progress") {
        rec.status = "completed"
    }
    return rec
}

function mergeArgs(state, event, isDone) {
    if (state.calls.length > 32) { state.invalidTool = true; return }
    const id = event.item_id
    if (typeof id !== "string" || !id) { state.invalidTool = true; return }
    let rec = state.byId[id]
    if (!rec) {
        rec = {id, callId: "", name: "", arguments: "", argsDone: false, seenItem: false, status: ""}
        state.calls.push(rec)
        state.byId[id] = rec
    }
    if ((event.arguments?.length ?? 0) > 1048576 || rec.arguments.length + (event.delta?.length ?? 0) > 1048576) {
        state.invalidTool = true
        return
    }
    if (isDone) {
        if (typeof event.arguments !== "string") { state.invalidTool = true; return }
        if ((rec.arguments || rec.argsDone) && rec.arguments !== event.arguments) { state.invalidTool = true; return }
        rec.arguments = event.arguments
        rec.argsDone = true
    } else {
        if (typeof event.delta !== "string") { state.invalidTool = true; return }
        if (rec.argsDone && event.delta) { state.invalidTool = true; return }
        rec.arguments += event.delta
    }
}

function consume(state, line) {
    if (state.done) return {}
    const raw = line.trim().replace(/^data:\s*/, "")
    if (!raw.startsWith("{")) return {}
    let event
    try { event = JSON.parse(raw) } catch (error) { state.invalid = true; return {} }
    if (event.error || event.type === "error" || event.type === "response.failed"
            || event.type === "response.incomplete" || event.type === "response.cancelled") {
        state.done = true
        return {finished: true, error: event.error?.message || event.message || event.response?.error?.message
            || event.response?.incomplete_details?.reason || "Incomplete response."}
    }
    switch (event.type) {
    case "response.reasoning_summary_text.delta":
    case "response.reasoning_text.delta":
        return {reasoning: event.delta}
    case "response.output_text.delta":
    case "response.refusal.delta":
        state.emitted = state.emitted || !!event.delta
        return {text: event.delta}
    case "response.output_text.done":
    case "response.refusal.done": {
        if (state.emitted) return {}
        const text = event.text || event.refusal
        if (!text) return {}
        state.emitted = true
        return {text}
    }
    case "response.output_item.added":
    case "response.output_item.done":
        if (event.item?.type === "function_call")
            mergeCall(state, event.item, event.type === "response.output_item.done")
        return {}
    case "response.function_call_arguments.delta":
    case "response.function_call_arguments.done":
        mergeArgs(state, event, event.type === "response.function_call_arguments.done")
        return {}
    case "response.completed":
        break
    default:
        return {}
    }

    state.done = true
    const response = event.response
    if (!response || response.error || (response.status && response.status !== "completed"))
        return {finished: true, error: response?.error?.message || "Incomplete response."}
    const result = {finished: true}
    const usage = response.usage
    if (usage) result.tokenUsage = {input: usage.input_tokens || 0, output: usage.output_tokens || 0,
        total: usage.total_tokens || 0, cacheRead: usage.input_tokens_details?.cached_tokens || 0,
        reasoningTokens: usage.output_tokens_details?.reasoning_tokens || 0}
    const output = Array.isArray(response.output) ? response.output : []
    if (!state.emitted) {
        for (const item of output) {
            if (item?.type !== "message") continue
            for (const part of item.content || []) {
                const chunk = part?.text || part?.refusal || ""
                if (chunk) result.text = (result.text || "") + chunk
            }
        }
    }
    // Dispatch only fully completed calls. Deltas can contain partial JSON,
    // and failure or cancellation may arrive after the last arguments event.
    const finalOrder = []
    for (const item of output) {
        if (item?.type !== "function_call") continue
        const rec = mergeCall(state, item, true)
        if (rec && finalOrder.indexOf(rec) === -1) finalOrder.push(rec)
    }
    const ordered = finalOrder.length === state.calls.length ? finalOrder : state.calls
    if (state.invalidTool || ordered.length > 32 || (ordered.length && (state.invalid || ordered.some(c => !c.seenItem))))
        return result.tokenUsage ? {finished: true, invalidTool: true, tokenUsage: result.tokenUsage}
            : {finished: true, invalidTool: true}
    if (ordered.length > 0) {
        const functionCalls = []
        for (const call of ordered) {
            let args
            try { args = JSON.parse(call.arguments) } catch (error) { args = null }
            if (call.callId && call.name && args && typeof args === "object" && !Array.isArray(args)
                    && (!call.status || call.status === "completed")) {
                functionCalls.push({name: call.name, id: call.callId, args})
            } else {
                result.error = "Incomplete tool call."
                return result
            }
        }
        result.functionCalls = functionCalls
    }
    return result
}
