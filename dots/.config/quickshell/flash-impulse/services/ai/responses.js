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
        data.parallel_tool_calls = false
        data.tools = chat.tools.map(tool => Object.assign({}, tool.function, {type: "function", strict: false}))
    }
    return data
}

function newStream() {
    return {done: false, emitted: false, call: null, invalid: false}
}

function finishStream(state) {
    if (state.done) return {}
    state.done = true
    return {finished: true, error: "The response stream ended before completion."}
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
    case "response.refusal.done":
        if (state.emitted) return {}
        state.emitted = true
        return {text: event.text || event.refusal}
    case "response.output_item.added":
    case "response.output_item.done":
        if (event.item?.type === "function_call") {
            if (state.call && event.item.call_id !== state.call.call_id) state.invalid = true
            else state.call = event.item
        }
        return {}
    case "response.function_call_arguments.delta":
    case "response.function_call_arguments.done":
        if (state.call && event.item_id === state.call.id)
            state.call.arguments = event.arguments ?? ((state.call.arguments || "") + (event.delta || ""))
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
    const output = response.output || []
    if (!state.emitted) {
        for (const item of output) {
            if (item.type !== "message") continue
            for (const part of item.content || [])
                result.text = (result.text || "") + (part.text || part.refusal || "")
        }
    }
    // Dispatch only fully completed calls. Deltas can contain partial JSON,
    // and failure or cancellation may arrive after the last arguments event.
    const calls = output.filter(item => item.type === "function_call")
    if (calls.length > 1 || ((state.call || calls.length) && state.invalid)
            || (state.call && calls.length && calls[0].call_id !== state.call.call_id))
        return {finished: true, invalidTool: true}
    const call = calls[0] || state.call
    if (call) {
        let args
        try { args = JSON.parse(call.arguments) } catch (error) { args = null }
        if (call.call_id && call.name && args && typeof args === "object" && !Array.isArray(args)
                && (!call.status || call.status === "completed")) {
            result.functionCall = {id: call.call_id, name: call.name, args}
        } else result.error = "Incomplete tool call."
    }
    return result
}
