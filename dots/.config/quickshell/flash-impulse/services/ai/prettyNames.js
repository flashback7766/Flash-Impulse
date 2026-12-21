// Build the small exception table once for the entire catalogue.
const brands = Object.create(null)
for (const word of ("DeepSeek GPT Claude Gemini Llama Gemma Phi Qwen Mistral Mixtral CodeLlama QwQ OpenAI GLM MiniMax MiMo Kimi HY Yi Ernie Hunyuan DeepSeekOCR " +
    "AWQ GPTQ GGUF FP8 FP16 BF16 FP4 INT4 INT8 IT VL VLM AI SFT DPO MoE").split(" "))
    brands[word.toLowerCase()] = word

/* Standalone model-label formatter for Qt 6 QML JS and Node vm. */
function prettyName(id, apiName, customName) {
    function text(v) { return v == null ? "" : String(v); }
    function clean(v) {
        return text(v)
            .replace(/[\u00AD\u200B-\u200F\u202A-\u202E\u2060\u2066-\u2069\uFEFF]/g, "")
            .replace(/[\u0000-\u001F\u007F-\u009F]/g, " ")
            .replace(/\s+/g, " ").trim();
    }
    var custom = clean(customName);
    if (custom) { return custom; }

    var rawId = clean(id);
    var slash = rawId.lastIndexOf("/");
    var vendor = slash >= 0 ? rawId.slice(0, slash).split("/").pop() : "";
    var vendorKey = vendor.toLowerCase().replace(/[^a-z0-9]/g, "");
    var knownVendors = { openai: 1, anthropic: 1, google: 1, deepseek: 1, meta: 1, mistral: 1, mistralai: 1, qwen: 1, alibaba: 1, xai: 1, microsoft: 1, nvidia: 1, cohere: 1 };
    function isVendor(s) {
        var key = s.toLowerCase().replace(/[^a-z0-9]/g, "");
        if (!key) { return false; }
        if (vendorKey && (key === vendorKey || vendorKey.indexOf(key) === 0 || key.indexOf(vendorKey) === 0)) { return true; }
        return knownVendors[key] === 1;
    }
    var api = clean(apiName);
    if (api) {
        var p = api.match(/^([^:|/]{2,30}?)\s*[:|/]\s*(.+)$/);
        if (p && isVendor(p[1].trim())) { api = p[2].trim(); }
        var machine = !api || api.toLowerCase() === rawId.toLowerCase() || api.indexOf("/") >= 0 || /^[a-z0-9][a-z0-9._:\/-]*$/.test(api);
        if (!machine) { return api; }
    }

    var cut = slash;
    var raw = (cut >= 0 ? rawId.slice(cut + 1) : rawId).replace(/\.gguf$/i, "")
        .replace(/[-_]20\d{2}-\d\d-\d\d$/, "");
    var parts = raw.split(":");
    function splitTokens(value) {
        return value.replace(/\b(i?q\d+)_([a-z0-9]+)(?:_([a-z0-9]+))?(?=[-\s]|$)/gi,
            function (_, q, type, suffix) { return q + "." + type + (suffix ? "." + suffix : ""); })
            .split(/[-_\s]+/).filter(Boolean);
    }
    var tokens = splitTokens(parts.shift());
    var merged = [], i;
    for (i = 0; i < tokens.length; i++) {
        var t = tokens[i];
        if (!t || /^20\d{6}$/.test(t)) { continue; }
        if (/^\d{1,2}$/.test(t) && i + 1 < tokens.length && /^\d{1,2}$/.test(tokens[i + 1])) {
            var version = t;
            while (i + 1 < tokens.length && /^\d{1,2}$/.test(tokens[i + 1])) { version += "." + tokens[++i]; }
            merged.push(version);
        } else { merged.push(t); }
    }
    function title(s) {
        var low = s.toLowerCase();
        if (/^i?q\d+(?:\.[a-z0-9]+){1,2}$/i.test(s)) return s.toUpperCase().replace(/\./g, "_")
        if (brands[low]) { return brands[low]; }
        if (/^v\d/i.test(s) && /^[vV][\d.]+[a-z]?$/.test(s)) { return "V" + s.slice(1).toLowerCase(); }
        if (/^[oO]\d+(?:\.\d+)?[a-z]?$/.test(s)) { return s.toLowerCase(); }
        if (/^[rR]\d+$/.test(s)) { return "R" + s.slice(1); }
        if (/^a\d+b$/i.test(s)) { return s.toUpperCase(); }
        if (/^qwen\d/i.test(s)) { return "Qwen" + s.slice(4).toLowerCase(); }
        if (/^gpt([0-9].*)$/i.test(s)) { return "GPT-" + s.slice(3).toLowerCase(); }
        if (/^gptoss$/i.test(s)) { return "GPT-OSS"; }
        var attached = s.match(/^(deepseek|claude|gemini|llama|gemma|phi|mistral|codellama)(v?\d.*)$/i);
        if (attached) { return brands[attached[1].toLowerCase()] + " " + title(attached[2]); }
        if (/^m\d+(?:\.\d+)*$/i.test(s)) return s.toUpperCase()
        if (/^k\d+(?:\.\d+)*$/i.test(s)) return s.toUpperCase()
        var size = s.match(/^(\d+(?:\.\d+)?)([bm])$/i);
        if (size) { return size[1] + size[2].toUpperCase(); }
        var moe = s.match(/^(\d+x\d+)([bm])$/i);
        if (moe) { return moe[1] + moe[2].toUpperCase(); }
        if (/^\d+k$/i.test(s)) { return s.toUpperCase(); }
        if (/^\d+(?:\.\d+)?[a-z]$/i.test(s)) { return s.slice(0, -1) + s.slice(-1).toLowerCase(); }

        if (/^\d+(?:\.\d+)*$/.test(s) || /[A-Z]/.test(s)) { return s; }
        return s.charAt(0).toUpperCase() + s.slice(1);
    }
    function tagParts(tag) {
        if (!tag || /^latest$/i.test(tag)) { return []; }
        if (/^(?:i?q)\d+/i.test(tag)) { return [tag.toUpperCase()]; }
        return splitTokens(tag).map(title);
    }
    var out = [], extras = [];
    for (i = 0; i < merged.length; i++) {
        var tok = merged[i], low = tok.toLowerCase();
        var next = i + 1 < merged.length ? merged[i + 1].toLowerCase() : "";
        if (low === "gpt" && next && (/^(v?\d.*)$/.test(next) || next === "oss")) {
            var suffix = merged[++i];
            out.push("GPT-" + (next === "oss" ? "OSS" : title(suffix)));
            continue;
        }
        if (low === "flash" && next === "lite") { out.push("Flash-Lite"); i++; continue; }
        out.push(title(tok));
    }
    for (i = 0; i < parts.length; i++) {
        var tp = tagParts(parts[i].trim());
        if (!tp.length) { continue; }
        if (/^\d+(?:\.\d+)?[bB]$/.test(tp[0]) || /^\d+x\d+[bB]$/.test(tp[0])) {
            for (var j = 0; j < tp.length; j++) { out.push(tp[j]); }
        } else { extras.push(tp.join(" ")); }
    }
    var label = out.join(" ").trim();
    if (!label) { return "Unknown Model"; }
    return extras.length ? label + " (" + extras.join(", ") + ")" : label;
}
