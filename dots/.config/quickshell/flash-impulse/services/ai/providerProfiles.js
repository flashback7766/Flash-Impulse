// The profile id identifies an account. The API model id is opaque, case
// sensitive and may be identical on several servers.
const goBase = "https://opencode.ai/inference/go/v1"
const presets = [
    {id: "opencode-go", name: "OpenCode Go", format: "openai", baseUrl: goBase,
        link: "https://opencode.ai/console", symbol: "terminal"},
    {id: "openai", name: "OpenAI", format: "openai", baseUrl: "https://api.openai.com/v1",
        link: "https://platform.openai.com/api-keys", icon: "openai-symbolic"},
    {id: "openrouter", name: "OpenRouter", format: "openai", baseUrl: "https://openrouter.ai/api/v1",
        link: "https://openrouter.ai/keys", icon: "openrouter-symbolic"},
    {id: "gemini", name: "Google Gemini", format: "gemini", baseUrl: "https://generativelanguage.googleapis.com/v1beta",
        link: "https://aistudio.google.com/app/apikey", icon: "google-gemini-symbolic"},
    {id: "anthropic", name: "Anthropic", format: "anthropic", baseUrl: "https://api.anthropic.com/v1",
        link: "https://console.anthropic.com/settings/keys", icon: "anthropic-symbolic"},
    {id: "deepseek", name: "DeepSeek", format: "openai", baseUrl: "https://api.deepseek.com/v1",
        link: "https://platform.deepseek.com/api_keys", icon: "deepseek-symbolic"},
    {id: "groq", name: "Groq", format: "openai", baseUrl: "https://api.groq.com/openai/v1",
        link: "https://console.groq.com/keys", symbol: "speed"},
    {id: "mistral", name: "Mistral", format: "openai", baseUrl: "https://api.mistral.ai/v1",
        link: "https://console.mistral.ai/api-keys", icon: "mistral-symbolic"},
    {id: "ollama", name: "Ollama", format: "ollama", baseUrl: "http://127.0.0.1:11434",
        requiresKey: false, icon: "ollama-symbolic"},
    {id: "lmstudio", name: "LM Studio", format: "openai", baseUrl: "http://127.0.0.1:1234/v1",
        requiresKey: false},
    {id: "llamacpp", name: "llama.cpp", format: "openai", baseUrl: "http://127.0.0.1:8080/v1",
        requiresKey: false}
]

// Keep the original internal ids so old conversations and favourites resolve
// even when the provider's API name is different. A saved catalogue replaces
// only the defaults for its own provider.
const defaults = {
    gemini: [
        ["gemini-3.5-flash-lite", "gemini-3.5-flash-lite", 1048576],
        ["gemini-3.8-flash", "gemini-3.8-flash", 1048576],
        ["gemini-4-argon", "gemini-4-argon", 1048576]
    ],
    openrouter: [
        ["claude-haiku-4-5", "anthropic/claude-haiku-5.5", 1000000],
        ["claude-sonnet-5", "anthropic/claude-sonnet-5.5", 1000000],
        ["claude-opus-4-8", "anthropic/claude-opus-5.5", 1000000],
        ["claude-fable-5", "anthropic/claude-fable-5.1", 1000000],
        ["gpt-5.6-luna", "openai/gpt-6-luna", 1050000],
        ["gpt-5.6-terra", "openai/gpt-6.1-terra", 1050000],
        ["gpt-5.6-sol", "openai/gpt-6.1-sol", 1050000],
        ["gpt-6-astra", "openai/gpt-6-astra", 1050000]
    ]
}

function preset(id) {
    return presets.find(p => p.id === id)
}

function baseUrl(value, format) {
    const input = String(value ?? "").trim()
    const parts = /^(https?:\/\/[^/?#]+)(.*)$/i.exec(input)
    if (!parts) return input
    const origin = parts[1].toLowerCase()
    let path = parts[2].replace(/\/+$/, "")
    if (format === "gemini") {
        path = path.replace(/\?alt=sse$/i, "")
        if (!/[?#]/.test(path)) path = path.replace(/\/models(?:\/[^/]+)?$/i, "")
    } else if (format === "ollama") {
        return origin + path.replace(/\/(?:api\/tags|v1(?:\/chat\/completions)?)$/i, "")
    } else {
        path = path.replace(/\/(?:chat\/completions|messages|models|responses)$/i, "")
    }
    if (origin === "https://opencode.ai" && format === "openai" &&
            ["/inference/go", "/inference/go/openai/v1", "/zen/go/v1"].includes(path)) return goBase
    return origin + (path || (format === "gemini" ? "/v1beta" : "/v1"))
}

function isLocal(url) {
    return /^https?:\/\/(?:localhost|127\.0\.0\.1|\[::1\])(?::\d+)?(?:\/|$)/i.test(url)
}

function validUrl(url, policy) {
    if (typeof url !== "string" || url.length > 8192) return false
    const match = /^https?:\/\/([a-z0-9.-]+|\[[a-f0-9:]+\])(?::([0-9]{1,5}))?(?:\/[a-z0-9._~%+:,@=-]*)*$/i.exec(url)
    if (!match || (match[2] && (+match[2] < 1 || +match[2] > 65535))) return false
    const host = match[1]
    if (host.startsWith("[")) {
        const ip = host.slice(1, -1)
        const parts = ip.split(":").filter(Boolean)
        if (/:::|::.*::/.test(ip) || parts.some(part => part.length > 4)
                || (ip.includes("::") ? parts.length >= 8 : parts.length !== 8)) return false
    } else if (host.length > 253 || host.split(".").some(label =>
            !label || label.length > 63 || label.startsWith("-") || label.endsWith("-"))) return false
    return policy === 1 || (policy === 2 && isLocal(url))
}

function needsKey(profile) {
    // Go cannot list or use models anonymously. Old presets could be
    // saved with authentication switched off while the keyring was locked.
    return isGo(profile) || profile.requiresKey !== false
}

function validKey(value) {
    return typeof value === "string" && /^[\x20-\x7e]+$/.test(value) && !!value.trim()
}

function validModel(id) {
    if (typeof id !== "string" || !id.trim() || id.length > 1024
            || /[\u0000-\u001f\u007f\u202a-\u202e\u2066-\u2069]/.test(id)
            || /^\s*https?:\/\//i.test(id)) return false
    try { encodeURIComponent(id); return true } catch (e) { return false }
}

// A routing hint for Go only. Never forward this identity to a custom host.
function goSessionHeader(endpoint, digest) {
    if (!/^https:\/\/opencode\.ai\/(?:inference|zen)\/go\//i.test(endpoint)
            || !/^[0-9a-f]{32}$/.test(digest)) return ""
    return "x-opencode-session: fi-" + digest
}

function isGo(profile) {
    return profile.format === "openai" && baseUrl(profile.baseUrl, profile.format) === goBase
}

// Never send a key to a URL returned by a remote catalogue. Only accept the
// protocol hint and resolve it against fixed paths on the selected host.
function protocol(profile, row) {
    if (isGo(profile) && ["gemini", "anthropic", "responses", "openai"].includes(row.apiFormat))
        return row.apiFormat
    return profile.format === "ollama" ? "openai" : profile.format
}

function endpoint(profile, model, apiFormat = "") {
    if (isGo(profile)) {
        const format = protocol(profile, {apiFormat})
        const path = format === "anthropic" ? "anthropic/v1" : format === "gemini" ? "google/v1beta" : "openai/v1"
        return requestUrl("https://opencode.ai/inference/go/" + path, format, model)
    }
    return requestUrl(baseUrl(profile.baseUrl, profile.format), profile.format, model)
}

function requestUrl(url, format, model) {
    switch (format) {
    case "responses": return url + "/responses"
    case "gemini": return url + "/models/" + encodeURIComponent(model.replace(/^models\//, "")) + ":streamGenerateContent"
    case "anthropic": return url + "/messages"
    case "ollama": return url + "/v1/chat/completions"
    case "openai": return url + "/chat/completions"
    default: return ""
    }
}

function matchesPreset(profile) {
    const p = preset(profile.id)
    return !!p && p.format === profile.format && p.baseUrl === baseUrl(profile.baseUrl, profile.format)
}

function modelRow(row) {
    const data = {id: row.id, name: row.name || "", contextWindow: row.contextWindow || 0}
    if (row.apiFormat) data.apiFormat = row.apiFormat
    if (row.temperature === false) data.temperature = false
    if (row.tools === false) data.tools = false
    if (row.efforts?.length) {
        data.efforts = Array.from(row.efforts).filter(v =>
            ["none", "minimal", "low", "medium", "high", "xhigh", "max"].includes(v))
        if (data.efforts.includes(row.effort)) data.effort = row.effort
    }
    return data
}

function applyOptions(data, model) {
    if (!model.supportsTemperature) {
        delete data.temperature
        if (data.generationConfig) {
            delete data.generationConfig.temperature
            delete data.generationConfig.topP
            delete data.generationConfig.topK
        }
    }
    const effort = model.effort
    if (effort && model.efforts.includes(effort)) {
        switch (model.api_format) {
        case "responses": data.reasoning = Object.assign({}, data.reasoning, {effort}); break
        case "gemini":
            if (!data.generationConfig) data.generationConfig = {}
            data.generationConfig.thinkingConfig = Object.assign({}, data.generationConfig.thinkingConfig,
                {thinkingLevel: effort.toUpperCase()})
            break
        case "anthropic": data.output_config = Object.assign({}, data.output_config, {effort}); break
        case "openai": data.reasoning_effort = effort; break
        }
    }
    return data
}

function modelId(profile, raw) {
    if (matchesPreset(profile)) {
        const match = (defaults[profile.id] || []).find(row => row[1] === raw)
        if (match) return match[0]
    }
    return profile.id + "::" + encodeURIComponent(raw)
}

function logo(raw, fallback) {
    const id = String(raw).toLowerCase()
    if (id.includes("claude")) return "anthropic-symbolic"
    if (id.includes("deepseek")) return "deepseek-symbolic"
    if (id.includes("gemini") || id.includes("gemma")) return "google-gemini-symbolic"
    if (/(?:^|[\/_-])gpt(?:$|[-_.0-9])/.test(id)) return "openai-symbolic"
    if (id.includes("mistral")) return "mistral-symbolic"
    return fallback || "spark-symbolic"
}

function filteredModels(entries, query) {
    const words = query.toLowerCase().trim().split(/\s+/).filter(Boolean)
    return words.length ? entries.filter(entry => words.every(w => entry.search.includes(w))) : entries
}
