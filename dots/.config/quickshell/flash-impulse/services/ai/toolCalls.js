// Protocol adapters only collect data. Nothing runs until the whole response
// has a successful terminal event, a clean process exit and an allowed roster.
const maxCalls = 32

function newStream() {
    return {slots: [], size: 0, bad: false, closed: false}
}

function append(state, deltas) {
    if (!Array.isArray(deltas) || deltas.length > maxCalls || state.closed) {
        state.bad = true
        return
    }
    for (let i = 0; i < deltas.length; ++i) {
        const event = deltas[i]
        if (!event || typeof event !== "object" || (event.type && event.type !== "function")) {
            state.bad = true
            return
        }
        // Some compatible servers omit index on a complete list. With a
        // single anonymous fragment and several open slots, never guess.
        let index = event.index
        if (index == null) {
            if (deltas.length > 1) index = i
            else if (event.id) {
                index = state.slots.findIndex(s => s?.id === event.id)
                if (index < 0) index = state.slots.length
            } else if (state.slots.length <= 1) index = 0
        }
        if (!Number.isInteger(index) || index < 0 || index >= maxCalls) {
            state.bad = true
            return
        }
        const slot = state.slots[index] ?? {id: "", name: "", json: ""}
        const fn = event["function"]
        if ((event.id && (typeof event.id !== "string" || (slot.id && slot.id !== event.id)))
                || (fn != null && (typeof fn !== "object" || Array.isArray(fn)))
                || (fn?.name && (typeof fn.name !== "string" || (slot.name && slot.name !== fn.name)))
                || (fn?.arguments != null && typeof fn.arguments !== "string")) {
            state.bad = true
            return
        }
        if (event.id) slot.id = event.id
        if (fn?.name) slot.name = fn.name
        if (fn?.arguments) {
            state.size += fn.arguments.length
            if (state.size > 1048576) { state.bad = true; return }
            slot.json += fn.arguments
        }
        state.slots[index] = slot
    }
}

function close(state) {
    if (state.closed || !state.slots.length || state.bad) return {invalidTool: true}
    state.closed = true
    const calls = []
    for (const slot of state.slots) {
        if (!slot?.name) return {invalidTool: true}
        let args
        try { args = JSON.parse(slot.json || "{}") } catch (_) { return {invalidTool: true} }
        if (!args || Array.isArray(args) || typeof args !== "object") return {invalidTool: true}
        calls.push({name: slot.name, id: slot.id, args})
    }
    state.slots = []
    return {functionCalls: calls, finished: true}
}

// Normalize the ids once. The renderer, permission review, execution and
// history all use the same stable order, even when tasks finish in reverse.
function validate(calls, advertised, prefix) {
    if (!Array.isArray(calls) || !calls.length || calls.length > maxCalls) return {invalid: true}
    const ids = new Set()
    const result = []
    for (const call of calls) {
        if (!call || typeof call.name !== "string" || !call.name
                || (call.id != null && typeof call.id !== "string")
                || (call.args !== undefined && (!call.args || typeof call.args !== "object" || Array.isArray(call.args))))
            return {invalid: true}
        const id = call.id || ("call_" + prefix + "_" + result.length)
        if (ids.has(id) || id.length > 512 || /[\u0000-\u0020\u007f]/.test(id)) return {invalid: true}
        if (!advertised.includes(call.name)) return {disabled: true}
        ids.add(id)
        result.push({id, name: call.name, args: call.args ?? {}})
    }
    return {calls: result}
}

// UI-only detail rows never reach an API. A chat can have been interrupted,
// edited or truncated at a tool boundary. Skip an incomplete exchange instead
// of sending an orphan call or attaching its result to a different question.
function history(messages) {
    const src = messages.filter(m => !!m && m.role !== "interface" && !m.toolDetail)
    const out = []
    for (let i = 0; i < src.length; i++) {
        const m = src[i]
        if (m.role === "user" && m.functionName) continue
        if (m.role !== "assistant" || !m.functionName) {
            out.push(m)
            continue
        }
        const calls = m.functionCalls?.length ? m.functionCalls : [m.functionCall ?? {name: m.functionName}]
        const replies = src.slice(i + 1, i + 1 + calls.length)
        const complete = calls.length <= maxCalls && replies.length === calls.length && calls.every((c, j) =>
            c && replies[j].role === "user" && replies[j].functionName === c.name
            && (replies[j].toolCallId ? replies[j].toolCallId === c.id : calls.length === 1))
        if (complete) {
            out.push(m, ...replies)
            i += calls.length
        } else if (m.rawContent) {
            out.push({role: "assistant", rawContent: m.rawContent})
        }
    }
    return out
}
