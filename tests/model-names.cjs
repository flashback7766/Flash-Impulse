"use strict";
const fs = require("fs");
const path = require("path");
const vm = require("vm");
const assert = require("assert").strict;

const source = fs.readFileSync(path.join(__dirname, "../dots/.config/quickshell/flash-impulse/services/ai/prettyNames.js"), "utf8");
const ctx = vm.createContext({});
vm.runInContext(source, ctx, { filename: "prettyNames.js" });
assert.equal(typeof ctx.prettyName, "function");
assert.ok(!/\.pragma|\bmodule\.exports\b|\bexport\s/.test(source), "standalone QML-friendly source");

const P = ctx.prettyName;
const cases = [
  ["glm-5.3", "", "", "GLM 5.3"],
  ["mimo-v2.5-pro", "", "", "MiMo V2.5 Pro"],
  ["minimax-m2.5", "", "", "MiniMax M2.5"],
  ["kimi-k2.6", "", "", "Kimi K2.6"],
  ["opencode-go/deepseek-v4.1-flash", "", "Мой кодер (1214)", "Мой кодер (1214)"],
  ["llama3.3:70b-instruct-q4_K_M", "", "", "Llama 3.3 70B Instruct Q4_K_M"],
  ["custom/DeepSeek-R1-Q4_K_M.gguf", "", "", "DeepSeek R1 Q4_K_M"],
  ["gemma3:12b", "", "", "Gemma 3 12B"],
  ["phi4:latest", "", "", "Phi 4"],
  ["constructor", "", "", "Constructor"],
  ["deepseek/deepseek-v4.1-flash", "", "", "DeepSeek V4.1 Flash"],
  ["openai/gpt-4o-mini", "", "", "GPT-4o Mini"],
  ["anthropic/claude-3-5-sonnet-20241022", "", "", "Claude 3.5 Sonnet"],
  ["anthropic/claude-sonnet-4-5", "", "", "Claude Sonnet 4.5"],
  ["google/gemini-2.5-flash-lite", "", "", "Gemini 2.5 Flash-Lite"],
  ["meta-llama/llama-3.3-70b-instruct:free", "", "", "Llama 3.3 70B Instruct (Free)"],
  ["qwen2.5-coder:7b", "", "", "Qwen2.5 Coder 7B"],
  ["Qwen/Qwen3-32B-AWQ", "", "", "Qwen3 32B AWQ"],
  ["openai/o3-mini", "", "", "o3 Mini"],
  ["mistralai/Mistral-7B-Instruct-v0.3", "", "", "Mistral 7B Instruct V0.3"],
  ["openai/gpt-oss", "", "", "GPT-OSS"],
  ["openai/gpt-oss:20b", "", "", "GPT-OSS 20B"],
  ["deepseek/deepseek-chat:latest", "", "", "DeepSeek Chat"],
  ["ollama/llama3:latest", "", "", "Llama 3"],
  ["Qwen/QwQ-32B", "", "", "QwQ 32B"],
  ["deepseek/deepseek-r1", "", "", "DeepSeek R1"],
  ["gpt-4.1-mini", "", "", "GPT-4.1 Mini"],
  ["mistral", "", "", "Mistral"],
  ["meta-llama/llama-3.3-70b-instruct:free:latest", "", "", "Llama 3.3 70B Instruct (Free)"],
  ["qwen2.5-coder:7b-instruct", "", "", "Qwen2.5 Coder 7B Instruct"],
  ["deepseek/deepseek-v4.1-flash:q4_k_m", "", "", "DeepSeek V4.1 Flash (Q4_K_M)"],
  ["acme/\u043d\u0435\u0439\u0440\u043e-\u043c\u043e\u0434\u0435\u043b\u044c-v2", "", "", "\u041d\u0435\u0439\u0440\u043e \u041c\u043e\u0434\u0435\u043b\u044c V2"],
  ["local/\u661f\u706b-\u5927\u6a21\u578b-v2", "", "", "\u661f\u706b \u5927\u6a21\u578b V2"],
  ["  openai/\u200Bgpt-4o-mini\u0007 ", "", "", "GPT-4o Mini"],
  ["openai/gpt-4o", "\u200BOpenAI: GPT-4o\u0000", "", "GPT-4o"],
  ["openai/gpt-4o-mini", "OpenAI: GPT-4o mini", "", "GPT-4o mini"],
  ["google/gemini-2.5-flash-lite", "Google: Gemini 2.5 Flash-Lite", "", "Gemini 2.5 Flash-Lite"],
  ["meta-llama/llama-3.3-70b-instruct", "Meta: Llama 3.3 70B Instruct", "", "Llama 3.3 70B Instruct"],
  ["anthropic/claude-sonnet-4-5", "Anthropic: Claude Sonnet 4.5", "", "Claude Sonnet 4.5"],
  ["deepseek/deepseek-v4.1-flash", "DeepSeek: DeepSeek V4.1 Flash", "", "DeepSeek V4.1 Flash"],
  ["openai/gpt-4o", "GPT-4o", "", "GPT-4o"],
  ["openai/gpt-4o", "gpt-4o", "", "GPT-4o"],
  ["openai/gpt-4o-mini", "gpt-4o-mini", "", "GPT-4o Mini"],
  ["anthropic/claude-sonnet-4-5", "claude-sonnet-4-5-20250929", "", "Claude Sonnet 4.5"],
  ["anthropic/claude-sonnet-4-5", "Claude Sonnet 4.5 (latest)", "", "Claude Sonnet 4.5 (latest)"],
  ["openai/gpt-4o", "OpenAI: GPT-4o", "My Custom ID", "My Custom ID"],
  ["openai/gpt-4o", "OpenAI: GPT-4o", "  \u200Bmy custom NAME\u0000  ", "my custom NAME"],
  ["openai/gpt-4o", "OpenAI: GPT-4o", "", "GPT-4o"],
  ["unknown/whatever", "Custom Human Name", "", "Custom Human Name"],
  ["unknown/whatever", "\u8d85\u5f3a\u6a21\u578b", "", "\u8d85\u5f3a\u6a21\u578b"],
  ["openai/gpt-4o", "OpenAI: GPT-4o", "   ", "GPT-4o"],
  ["", "", "", "Unknown Model"],
  ["openai/", "", "", "Unknown Model"]
];

for (const [id, api, custom, expected] of cases) {
  const before = id;
  const actual = P(id, api, custom);
  assert.equal(actual, expected, JSON.stringify({ id, api, custom }));
  assert.equal(id, before, "input id must never change");
}

assert.equal(P("some/raw-id"), "Raw Id");
assert.equal(P("some-raw-id", undefined, undefined), "Some Raw Id");
console.log(`prettyName: ${cases.length + 2} assertions passed`);
