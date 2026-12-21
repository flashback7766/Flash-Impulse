"use strict";
const fs = require("fs");
const path = require("path");
const vm = require("vm");
const assert = require("assert").strict;

const source = fs.readFileSync(path.join(__dirname, "../dots/.config/quickshell/flash-impulse/services/ai/providerProfiles.js"), "utf8");
const ctx = vm.createContext({});
vm.runInContext(source, ctx, { filename: "providerProfiles.js" });

const { preset, baseUrl, isLocal, validUrl, validModel, endpoint, matchesPreset, modelId, logo, filteredModels } = ctx;

let count = 0;
const eq = (actual, expected, msg) => { count++; assert.equal(actual, expected, msg); };
const neq = (actual, expected, msg) => { count++; assert.notEqual(actual, expected, msg); };
const deq = (actual, expected, msg) => { count++; assert.deepEqual(actual, expected, msg); };

// Local-only URL policy.
const localUrls = [
  "http://localhost",
  "https://localhost/v1",
  "http://localhost:11434/v1",
  "http://127.0.0.1:8080/v1",
  "https://127.0.0.1",
  "http://[::1]",
  "https://[::1]:8443/api/v1-beta"
];
for (const url of localUrls) {
  eq(isLocal(url), true, `isLocal ${url}`);
  eq(validUrl(url, 2), true, `local policy ${url}`);
  eq(validUrl(url, 1), true, `open policy ${url}`);
}
const remoteUrls = [
  "https://api.openai.com/v1",
  "http://192.168.1.10:8080/v1",
  "http://127.0.0.2:8080",
  "http://localhost.evil.com/v1",
  "http://127.0.0.1.evil.com/v1",
  "https://[::2]/v1",
  "http://[2001:db8::1]:8080/v1"
];
for (const url of remoteUrls) {
  eq(isLocal(url), false, `remote isLocal ${url}`);
  eq(validUrl(url, 2), false, `local policy rejects ${url}`);
  eq(validUrl(url, 1), true, `open policy accepts ${url}`);
}
for (const url of [
  "https://-bad.example", "https://.", "https://host..test", "http://[a]", "https://[:::]",
  "https://test/?key=secret", "http://test/#fragment", "", "localhost:11434", "ftp://localhost/v1", "http://", "http:///v1",
  "http://localhost:", "http://localhost:abc", "http://localhost:0/v1",
  "http://localhost:65536/v1", "http://localhost:123456/v1",
  "http://user@localhost/v1", "http://localhost/a b", "javascript:alert(1)"
]) {
  eq(validUrl(url, 1), false, `invalid URL ${url}`);
  eq(validUrl(url, 2), false, `invalid local URL ${url}`);
}
eq(validUrl("http://localhost:1", 2), true);
eq(validUrl("http://localhost:65535", 2), true);
eq(validUrl("http://localhost:11434", 0), false);
eq(validUrl("http://localhost:11434"), false);
eq(validUrl("http://localhost:11434", 3), false);

// Model id validation boundaries.
eq(validModel("models/gemini-3.5-flash"), true);
eq(validModel("a".repeat(1024)), true);
eq(validModel("a".repeat(1025)), false);
eq(validModel(""), false);
eq(validModel("   "), false);
eq(validModel(null), false);
eq(validModel(42), false);
eq(validModel("bad\ud800"), false);
eq(validModel("模型-😊"), true);
eq(ctx.validKey("bad\r\nextra-header"), false);
eq(ctx.validKey("fixture-key"), true);
eq(validModel("a\nb"), false);
eq(validModel("https://example.com/model"), false);
eq(validModel("HTTP://example.com/model"), false);

// Endpoint building, protocols and full-path normalization.
const openaiFull = { id: "openai", format: "openai", baseUrl: "https://api.openai.com/v1/chat/completions/" };
eq(baseUrl(openaiFull.baseUrl, "openai"), "https://api.openai.com/v1");
eq(endpoint(openaiFull, "gpt-5"), "https://api.openai.com/v1/chat/completions");
eq(baseUrl("https://api.openai.com", "openai"), "https://api.openai.com/v1");

const anthropicFull = { id: "anthropic", format: "anthropic", baseUrl: "https://api.anthropic.com/v1/messages/" };
eq(baseUrl(anthropicFull.baseUrl, "anthropic"), "https://api.anthropic.com/v1");
eq(endpoint(anthropicFull, "claude-sonnet-5"), "https://api.anthropic.com/v1/messages");
eq(baseUrl("https://api.anthropic.com", "anthropic"), "https://api.anthropic.com/v1");

for (const value of [
  "http://127.0.0.1:11434",
  "http://127.0.0.1:11434/",
  "http://127.0.0.1:11434/v1",
  "http://127.0.0.1:11434/v1/chat/completions",
  "http://127.0.0.1:11434/api/tags/"
]) {
  eq(baseUrl(value, "ollama"), "http://127.0.0.1:11434", `ollama base ${value}`);
}
eq(endpoint({ format: "ollama", baseUrl: "http://127.0.0.1:11434/api/tags" }, "llama3"),
  "http://127.0.0.1:11434/v1/chat/completions");

const geminiHost = "https://generativelanguage.googleapis.com";
eq(baseUrl(geminiHost, "gemini"), geminiHost + "/v1beta");
eq(baseUrl(geminiHost + "/v1beta/models", "gemini"), geminiHost + "/v1beta");
eq(baseUrl(geminiHost + "/v1beta/models/gemini-3.5-flash:streamGenerateContent", "gemini"),
  geminiHost + "/v1beta");
eq(endpoint({
  format: "gemini",
  baseUrl: geminiHost + "/v1beta/models/gemini-3.5-flash:streamGenerateContent/"
}, "models/gemini-3.5-flash"),
  geminiHost + "/v1beta/models/gemini-3.5-flash:streamGenerateContent");
eq(endpoint({ format: "gemini", baseUrl: geminiHost }, "models/google/gemma 3"),
  geminiHost + "/v1beta/models/google%2Fgemma%203:streamGenerateContent");

eq(endpoint({ format: "unknown", baseUrl: "https://example.com/v1" }, "m"), "");
eq(endpoint({ format: undefined, baseUrl: "https://example.com/v1" }, "m"), "");

// Raw model id identity, preset mapping and accounts.
const go = preset("opencode-go");
eq(go.baseUrl, "https://opencode.ai/inference/go/v1");
const goApi = "https://opencode.ai/inference/go";
eq(endpoint(go, "deepseek-v4.1-flash"), goApi + "/openai/v1/chat/completions");
eq(endpoint(go, "mini", "anthropic"), goApi + "/anthropic/v1/messages");
eq(endpoint(go, "gpt", "responses"), goApi + "/openai/v1/responses");
eq(endpoint(go, "g", "gemini"), goApi + "/google/v1beta/models/g:streamGenerateContent");
eq(endpoint(preset("groq"), "lama"), "https://api.groq.com/openai/v1/chat/completions");
eq(endpoint(preset("mistral"), "chat"), "https://api.mistral.ai/v1/chat/completions");
eq(endpoint({ ...go, baseUrl: "https://my.example/v1" }, "m", "anthropic"),
  "https://my.example/v1/chat/completions");
const options = {supportsTemperature: false, efforts: ["high","max"], effort: "max", api_format: "openai"};
const data = ctx.applyOptions({temperature: 0.2}, options);
eq("temperature" in data, false);
eq(data.reasoning_effort, "max");
eq(ctx.applyOptions({}, { ...options, api_format: "responses" }).reasoning.effort, "max");
eq(ctx.applyOptions({}, { ...options, effort: "unknown" }).reasoning_effort, undefined);
const openai = preset("openai");
const openrouter = preset("openrouter");
const gemini = preset("gemini");
eq(preset("missing"), undefined);
eq(matchesPreset(openai), true);
eq(matchesPreset({ ...openai, baseUrl: "https://api.openai.com/v1/chat/completions" }), true);
eq(matchesPreset({ ...openai, baseUrl: "https://api.openai.com/v2" }), false);
eq(matchesPreset({ ...openai, format: "anthropic" }), false);
eq(matchesPreset({ ...openai, id: "custom" }), false);

eq(modelId(openai, "gpt-5.6"), "openai::gpt-5.6");
eq(modelId(openrouter, "anthropic/claude-haiku-5.5"), "claude-haiku-4-5");
eq(modelId(openrouter, "openai/gpt-6-luna"), "gpt-5.6-luna");
eq(modelId(openrouter, "openai/gpt-6.1-luna"), "openrouter::openai%2Fgpt-6.1-luna");
eq(modelId(gemini, "gemini-3.5-flash-lite"), "gemini-3.5-flash-lite");
eq(modelId(gemini, "gemini-3.5-flash-lite-pro"), "gemini::gemini-3.5-flash-lite-pro");

const fullGemini = {
  ...gemini,
  baseUrl: gemini.baseUrl + "/models/gemini-3.8-flash:streamGenerateContent"
};
eq(matchesPreset(fullGemini), true);
eq(modelId(fullGemini, "gemini-3.8-flash"), "gemini-3.8-flash");

const proxyOpenrouter = { ...openrouter, baseUrl: "https://proxy.example.com/v1" };
eq(matchesPreset(proxyOpenrouter), false);
eq(modelId(proxyOpenrouter, "anthropic/claude-haiku-5.5"),
  "openrouter::anthropic%2Fclaude-haiku-5.5");

const accountA = { id: "acct-a", format: "openai", baseUrl: "https://a.example/v1" };
const accountB = { id: "acct-b", format: "openai", baseUrl: "https://b.example/v1" };
const raw = "org/model:v1?x=1#frag";
const idA = modelId(accountA, raw);
const idB = modelId(accountB, raw);
eq(idA, "acct-a::org%2Fmodel%3Av1%3Fx%3D1%23frag");
eq(idB, "acct-b::org%2Fmodel%3Av1%3Fx%3D1%23frag");
neq(idA, idB, "same raw id on two accounts must not collide");
eq(modelId(accountA, raw), idA, "identity is stable for one account");

neq(modelId({ ...accountA, id: "one" }, raw), modelId({ ...accountA, id: "two" }, raw));
neq(modelId(openrouter, "anthropic/claude-haiku-5.5"),
  modelId({ ...openrouter, id: "acct-openrouter" }, "anthropic/claude-haiku-5.5"));
neq(modelId(accountA, "GPT"), modelId(accountA, "gpt"), "raw id is case sensitive");
neq(modelId(openrouter, "anthropic/claude-haiku-5.5"),
  modelId(openrouter, "Anthropic/Claude-Haiku-5.5"));
neq(modelId(accountA, "a/b"), modelId(accountA, "a%2Fb"));
neq(modelId(accountA, "a b"), modelId(accountA, "a%20b"));
neq(modelId(accountA, "a::b"), modelId(accountA, "a%3A%3Ab"));
eq(modelId(accountA, "a%20b"), "acct-a::a%2520b");

// Search filtering.
const entries = [
  { id: "gpt-5", search: "gpt-5 openai gpt 5 flagship" },
  { id: "claude-sonnet", search: "claude sonnet anthropic 4.5" },
  { id: "gemini-flash", search: "gemini flash google 3.5" },
  { id: "deepseek-chat", search: "deepseek chat reasoning" }
];
const ids = list => list.map(entry => entry.id);
const allIds = ids(entries);
deq(ids(filteredModels(entries, "")), allIds);
deq(ids(filteredModels(entries, " \t\n ")), allIds);
eq(filteredModels(entries, "   "), entries);
deq(ids(filteredModels(entries, "GPT")), ["gpt-5"]);
deq(ids(filteredModels(entries, "  sonnet\t")), ["claude-sonnet"]);
deq(ids(filteredModels(entries, "google flash")), ["gemini-flash"]);
deq(ids(filteredModels(entries, "flash google")), ["gemini-flash"]);
deq(ids(filteredModels(entries, "anthropic 4.5")), ["claude-sonnet"]);
deq(ids(filteredModels(entries, "GPT gpt")), ["gpt-5"]);
deq(ids(filteredModels(entries, "seek")), ["deepseek-chat"]);
deq(ids(filteredModels(entries, "gpt google")), []);
deq(ids(filteredModels(entries, "nothing")), []);
neq(filteredModels(entries, "gpt"), entries);
deq(ids(entries), allIds, "filtering must not mutate entries");

// Logo selection basics.
eq(logo("openai/gpt-5", "fallback"), "openai-symbolic");
eq(logo("anthropic/claude-sonnet", "fallback"), "anthropic-symbolic");
eq(logo("deepseek/deepseek-chat", "fallback"), "deepseek-symbolic");
eq(logo("google/gemini-3.5", "fallback"), "google-gemini-symbolic");
eq(logo("mistralai/Mistral-7B", "fallback"), "mistral-symbolic");
eq(logo("acme/unknown", "custom-symbolic"), "custom-symbolic");
eq(logo("acme/unknown", ""), "spark-symbolic");
eq(logo("llama-3-GPTQ", "fallback"), "fallback");
eq(matchesPreset({ ...openai, baseUrl: "https://API.OPENAI.COM/v1" }), true);
eq(baseUrl(geminiHost + "/v1beta/models/special:streamGenerateContent?alt=sse", "gemini"),
  geminiHost + "/v1beta");
eq(validUrl(baseUrl(geminiHost + "/v1beta/models/special?key=test", "gemini"), 1), false);
eq(baseUrl("http://models", "openai"), "http://models/v1");

const digest = "db".repeat(16);
for (const api of ["openai", "gemini", "anthropic", "responses"]) {
  const url = endpoint(preset("opencode-go"), "fixture", api);
  eq(ctx.goSessionHeader(url, digest), "x-opencode-session: fi-" + digest);
  eq(ctx.goSessionHeader(url, digest + "\nInjected: value"), "");
  eq(ctx.goSessionHeader(url, ""), "");
}
for (const url of ["https://opencode.ai.evil/inference/go/", "https://opencode.ai@evil.test/inference/go/",
  "http://opencode.ai/inference/go/", "https://opencode.ai/inference/v1/", "https://other.example/v1/"]) {
  eq(ctx.goSessionHeader(url, digest), "");
}

eq(ctx.needsKey({...preset("opencode-go"),requiresKey:false}), true, "Go must authenticate even with a stale disabled toggle");
eq(ctx.needsKey({...preset("opencode-go"),baseUrl:"http://localhost:11434/v1",requiresKey:false}), false);
eq(ctx.needsKey(preset("ollama")), false);
eq(ctx.needsKey(preset("openai")), true);

console.log(`providerProfiles: ${count} assertions passed`);
