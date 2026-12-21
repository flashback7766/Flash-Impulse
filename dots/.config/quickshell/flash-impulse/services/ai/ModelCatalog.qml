pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.common
import qs.services
import "providerProfiles.js" as Profiles
import "prettyNames.js" as Names

// Only selected models become AiModel instances. The remote catalogue is
// transient, scoped to the open provider form and never queried on startup.
Scope {
    id: root
    property var entries: Object.create(null)
    property var ollama: []
    property bool claudeInstalled: false
    readonly property int policy: Config.options.policies.ai
    // JsonAdapter wraps nested arrays in Qt sequences, including after a reload.
    readonly property var profiles: Config.options.ai.providers
        .filter(p => p?.id && p.name && p.baseUrl && typeof p.models?.length === "number" && typeof p.models !== "string")
        .map(p => Object.assign({}, p, {models: Array.from(p.models).filter(m => Profiles.validModel(m?.id))}))
    readonly property var presets: Profiles.presets.filter(p => Profiles.validUrl(p.baseUrl, policy))
    signal rebuilt()
    Component { id: modelComponent; AiModel {} }
    Connections {
        target: Config.options.ai
        function onProvidersChanged() { deferredRebuild.restart() }
        function onExtraModelsChanged() { deferredRebuild.restart() }
        function onModelNamesChanged() { deferredRebuild.restart() }
    }
    onPolicyChanged: deferredRebuild.restart()
    Timer { id: deferredRebuild; interval: 0; onTriggered: root.rebuild() }
    Component.onCompleted: rebuild()

    function keyId(profile) {
        // Changing the base or API format must never forward an existing key.
        if (Profiles.matchesPreset(profile)) return profile.id
        return "provider_" + Qt.md5(JSON.stringify([profile.id, profile.format, Profiles.baseUrl(profile.baseUrl, profile.format)]))
    }
    function profile(id) {
        return profiles.find(p => p.id === id) ?? Profiles.preset(id)
    }
    function newProfile() {
        return {id: "custom_" + Date.now().toString(36) + "_" + Math.random().toString(36).slice(2, 8),
            format: "openai", name: "", baseUrl: "", requiresKey: true, models: []}
    }
    function ready(model) {
        return !!model && !model.invalid && (!model.requires_key ||
            Profiles.validKey(KeyringStorage.keyringData?.apiKeys?.[model.key_id]))
    }
    function pretty(id, name = "", alias = "") { return Names.prettyName(id, name, alias) }
    function historicalName(id) {
        if (!id) return ""
        if (entries[id]) return entries[id].name
        for (const key in Profiles.defaults) {
            const row = Profiles.defaults[key].find(r => r[0] === id)
            if (row) return pretty(row[1])
        }
        try { return pretty(decodeURIComponent(id.split("::").pop())) }
        catch (error) { return pretty(id) }
    }
    function aliasFor(id) {
        return Config.options.ai.modelNames.find(item => item.id === id)?.label ?? ""
    }
    function rename(id, label, effort = "") {
        const entry = entries[id]
        if (entry?.source === "provider" && effort !== entry.effort) {
            const p = profile(entry.providerId)
            if (p) {
                const rows = p.models.map(row => row.id === entry.model ? Object.assign({}, row, {effort}) : row)
                if (!save(p, rows, "")) return false
            }
        }
        const next = Config.options.ai.modelNames.filter(item => item.id !== id)
        if (label.trim()) next.push({id, label: label.trim()})
        Config.options.ai.modelNames = next
        return true
    }
    function save(profile, rows, key) {
        const p = {id: profile.id, name: profile.name.trim(), format: profile.format,
            baseUrl: Profiles.baseUrl(profile.baseUrl, profile.format), requiresKey: Profiles.needsKey(profile),
            models: rows.map(Profiles.modelRow)}
        if (!p.name || !Profiles.validUrl(p.baseUrl, policy) || !p.models.length
                || p.models.some(row => !Profiles.validModel(row.id) || !Profiles.endpoint(p, row.id))) return ""
        if (p.requiresKey) {
            const slot = keyId(p)
            if (!Profiles.validKey(key.trim() || KeyringStorage.keyringData?.apiKeys?.[slot])) return ""
            if (key.trim()) KeyringStorage.setNestedField(["apiKeys", slot], key.trim())
        }
        const next = Config.options.ai.providers.filter(item => item?.id !== p.id)
        Config.options.ai.providers = [...next, p]
        rebuild()
        return Profiles.modelId(p, p.models[0].id)
    }
    function forget(id) {
        const old = profile(id)
        if (!old) return
        Config.options.ai.providers = Config.options.ai.providers.filter(p => p?.id !== id)
        const slot = keyId(old)
        // A preset can share its key with legacy models. Never erase it implicitly.
        if (slot.startsWith("provider_") && KeyringStorage.keyringData?.apiKeys?.[slot])
            KeyringStorage.setNestedField(["apiKeys", slot], "")
        rebuild()
    }
    function updateExtra(index, modelId, url, name) {
        const list = [...Config.options.ai.extraModels]
        const previous = list[index]
        if (!previous || !Profiles.validModel(modelId) || !Profiles.validUrl(url, policy)) return false
        if (previous.requires_key !== false && previous.endpoint !== url) return false
        list[index] = Object.assign({}, previous, {model: modelId, endpoint: url, name: name.trim()})
        Config.options.ai.extraModels = list
        rebuild()
        return true
    }
    function remove(id) {
        const entry = entries[id]
        if (!entry) return
        if (entry.source === "extra") {
            Config.options.ai.extraModels = Config.options.ai.extraModels.filter((_, i) => i !== entry.extraIndex)
        } else if (entry.source === "provider") {
            const p = profile(entry.providerId)
            const rest = p.models.filter(m => m.id !== entry.model)
            if (!rest.length) return
            save(p, rest, "")
        } else return
        rename(id, "")
        rebuild()
    }

    function rebuild() {
        deferredRebuild.stop()
        const next = Object.create(null)
        const labels = new Map(Config.options.ai.modelNames.map(item => [item.id, item.label]))
        function insert(id, fields, displayName) {
            if (next[id] || !fields.model) return
            fields.automaticName = displayName
            fields.name = root.pretty(fields.model, displayName, labels.get(id) || "")
            fields.contextKnown = fields.contextWindow > 0
            if (!fields.contextKnown) fields.contextWindow = 131072
            if (fields.api_format === "claude-code" && (fields.source !== "cli" || root.policy !== 1)) return
            if (fields.api_format !== "claude-code") {
                const valid = Profiles.validUrl(fields.endpoint, root.policy)
                if (root.policy !== 1 && !valid) return
                fields.invalid = !valid || !Profiles.validModel(fields.model)
                    || !["openai", "gemini", "anthropic", "responses"].includes(fields.api_format)
            }
            next[id] = modelComponent.createObject(root, fields)
        }
        function add(profile, row, source) {
            if (!row || !Profiles.validModel(row.id)) return
            const preset = Profiles.matchesPreset(profile) ? Profiles.preset(profile.id) : null
            const endpoint = Profiles.endpoint(profile, row.id, row.apiFormat)
            if (!Profiles.validUrl(endpoint, root.policy)) return
            insert(Profiles.modelId(profile, row.id), {
                source, model: row.id, providerId: profile.id, providerName: profile.name,
                api_format: Profiles.protocol(profile, row), useBearer: Profiles.isGo(profile),
                supportsTemperature: row.temperature !== false, supportsTools: row.tools !== false,
                efforts: row.efforts ? Array.from(row.efforts) : [], effort: row.effort || "",
                endpoint, requires_key: Profiles.needsKey(profile),
                key_id: root.keyId(profile), key_get_link: preset?.link || "",
                icon: Profiles.logo(row.id, preset?.icon), contextWindow: row.contextWindow || 0,
                description: profile.name + " · " + row.id
            }, root.pretty(row.id, row.name))
        }
        if (policy === 1) {
            for (const id in Profiles.defaults) {
                if (profiles.some(p => p.id === id)) continue
                for (const row of Profiles.defaults[id])
                    add(Profiles.preset(id), {id: row[1], contextWindow: row[2]}, "default")
            }
            if (claudeInstalled) for (const model of ["haiku", "sonnet", "opus", "fable"])
                insert("cc-" + model, {source: "cli", model, api_format: "claude-code",
                    providerId: "claude-code", providerName: "Claude Code", requires_key: false,
                    icon: "anthropic-symbolic", description: "Claude Code · " + model}, "Claude " + root.pretty(model) + " · CLI")
        }
        for (const p of profiles) {
            for (const row of p.models) add(p, row, "provider")
        }
        // Keep user-provided names and route ids. Suffix collisions so two
        // local servers offering the same weights stay individually selectable.
        function extra(row, index) {
            if (!row?.model || typeof row.model !== "string") return
            const raw = row.model
            const endpoint = String(row.endpoint ?? "")
            const fromOllama = index === -1
            if (Object.values(next).some(m => m.model === raw && m.endpoint === endpoint
                    && (fromOllama || m.source === "provider") && m.requires_key === !!row.requires_key)) return
            let id = raw.replace(/:/g, "_").replace(/ /g, "-").replace(/\//g, "-")
            if (next[id] || id in Object.prototype) id += "::" + Qt.md5(endpoint + "|" + (row.key_id || "")).slice(0, 8)
            const p = Profiles.presets.find(item => Profiles.endpoint(item, raw) === endpoint)
            const local = Profiles.isLocal(endpoint)
            const provider = p?.name || row.key_id || (local ? Translation.tr("Local") : Translation.tr("Custom"))
            const label = String(row.name ?? "")
            const generated = label.startsWith("Custom: DS R1 Dstl.")
            insert(id, {source: fromOllama ? "ollama" : "extra", extraIndex: index, model: raw,
                providerId: p?.id || "", providerName: provider, endpoint,
                description: row.description || provider + " · " + raw, api_format: row.api_format || "openai",
                requires_key: row.requires_key !== false, key_id: row.key_id || "",
                key_get_link: row.key_get_link || "", key_get_description: row.key_get_description || "",
                contextWindow: row.contextWindow || 0, homepage: row.homepage || "",
                icon: row.icon || Profiles.logo(raw, p?.icon), extraParams: row.extraParams || {}
            }, root.pretty(raw, "", generated ? "" : label))
        }
        Config.options.ai.extraModels.forEach(extra)
        if (!profiles.some(p => p.id === "ollama")) {
            for (const model of ollama) extra({model, endpoint: "http://localhost:11434/v1/chat/completions",
                requires_key: false, icon: "ollama-symbolic"}, -1)
        }
        const previous = entries
        entries = next
        rebuilt()
        for (const id in previous) previous[id]?.destroy()
    }

    Process {
        running: root.policy === 1
        command: ["sh", "-c", "command -v claude >/dev/null"]
        onExited: exitCode => {
            root.claudeInstalled = exitCode === 0
            deferredRebuild.restart()
        }
    }
    Process {
        // Only query the installed CLI. An explicit provider refresh uses the
        // HTTP catalogue below, including when there is no local CLI.
        running: root.policy !== 0
        command: ["bash", "-c", "command -v ollama >/dev/null && exec env OLLAMA_HOST=127.0.0.1:11434 ollama list"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.ollama = text.trim().split("\n").slice(1).map(line => line.trim().split(/\s+/)[0]).filter(Boolean)
                if (root.ollama.length) root.rebuild()
            }
        }
    }
}
