"use strict";
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

const code = fs.readFileSync(path.join(__dirname, "../dots/.config/quickshell/flash-impulse/services/ai/responses.js"), "utf8");
const ctx = vm.createContext({});
vm.runInContext(code, ctx, { filename: "responses.js" });
const { toRequest, newStream, consume, finishStream } = ctx;
for (const fn of [toRequest, newStream, consume, finishStream]) assert.equal(typeof fn, "function");

const sse = (obj) => `data: ${JSON.stringify(obj)}`;
const isObj = (v) => typeof v === "object" && v !== null;
const readText = (c) => (typeof c === "string" ? c : c.map((p) => p.text).join(""));
const readArgs = (a) => (typeof a === "string" ? JSON.parse(a) : a);
const hasErr = (r) => typeof r.error === "string" && r.error.length > 0;

// 1. toRequest: system, user/assistant text, image_url, tool_calls, tool output, tools, temperature
const req = toRequest({
  model: "gpt-5",
  messages: [
    { role: "system", content: "Be concise." },
    { role: "user", content: "Hi" },
    { role: "user", content: [{ type: "text", text: "See img" }, { type: "image_url", image_url: { url: "data:image/png;base64,AA==" } }] },
    { role: "assistant", content: "Sure" },
    { role: "assistant", tool_calls: [{ id: "c1", type: "function", function: { name: "get_w", arguments: '{"city":"NYC"}' } }] },
    { role: "tool", tool_call_id: "c1", content: "72F" },
  ],
  tools: [{ type: "function", function: { name: "get_w", description: "Weather", parameters: { type: "object" } } }],
});
assert.equal(req.model, "gpt-5"); assert.equal(req.stream, true); assert.equal(req.store, false);
assert.equal(req.instructions, "Be concise."); assert.equal(req.parallel_tool_calls, false); assert.equal("temperature" in req, false);
assert.equal(Array.isArray(req.tools) && req.tools.length, 1);
assert.equal(req.tools[0].type, "function"); assert.equal(req.tools[0].name, "get_w");
assert.equal(req.tools[0].description, "Weather"); assert.equal(req.tools[0].strict, false); assert.equal(req.tools[0].parameters.type, "object");
assert.equal(Array.isArray(req.input) && req.input.length, 5);
assert.equal(req.input.some((x) => x.role === "system"), false);
assert.equal(readText(req.input[0].content), "Hi");
assert.equal(req.input[1].content[0].type, "input_text"); assert.equal(req.input[1].content[0].text, "See img");
assert.equal(req.input[1].content[1].type, "input_image"); assert.equal(req.input[1].content[1].image_url, "data:image/png;base64,AA==");
assert.equal(readText(req.input[2].content), "Sure");
assert.equal(req.input[3].type, "function_call"); assert.equal(req.input[3].call_id, "c1");
assert.equal(req.input[3].name, "get_w"); assert.equal(req.input[3].arguments, '{"city":"NYC"}');
assert.equal(req.input[4].type, "function_call_output"); assert.equal(req.input[4].call_id, "c1"); assert.equal(req.input[4].output, "72F");
assert.equal(toRequest({ model: "gpt-5", messages: [{ role: "user", content: "x" }], temperature: 0.3 }).temperature, 0.3);

// 2. Streaming text, raw JSON, refusal, reasoning, dedupe done/completed, usage, finishStream
let st = newStream();
assert.equal(isObj(st), true);
assert.equal(isObj(consume(st, "event: response.created")), true);
assert.equal(isObj(consume(st, "")), true);
assert.equal(consume(st, sse({ type: "response.output_text.delta", delta: "Hel" })).text, "Hel");
assert.equal(consume(st, JSON.stringify({ type: "response.output_text.delta", delta: "lo" })).text, "lo");
assert.ok(!consume(st, sse({ type: "response.output_text.done", text: "Hello" })).text);
assert.equal(consume(st, sse({ type: "response.refusal.delta", delta: "!" })).text, "!");
assert.equal(consume(st, sse({ type: "response.reasoning_summary_text.delta", delta: "hmm" })).reasoning, "hmm");
let r = consume(st, sse({ type: "response.completed", response: { output: [{ type: "message", content: [{ type: "output_text", text: "Hello" }] }], usage: { input_tokens: 10, output_tokens: 5, total_tokens: 15, input_tokens_details: { cached_tokens: 3 } } } }));
assert.equal(r.finished, true); assert.ok(!r.text);
assert.equal(r.tokenUsage.input, 10); assert.equal(r.tokenUsage.output, 5); assert.equal(r.tokenUsage.total, 15); assert.equal(r.tokenUsage.cacheRead, 3);
assert.equal(Object.keys(finishStream(st)).length, 0);

// 3. Fallback text on output_text.done and response.completed
st = newStream();
assert.equal(consume(st, sse({ type: "response.output_text.done", text: "OnlyDone" })).text, "OnlyDone");
assert.ok(!consume(st, sse({ type: "response.completed", response: { output: [{ type: "message", content: [{ type: "output_text", text: "OnlyDone" }] }] } })).text);
st = newStream();
r = consume(st, sse({ type: "response.completed", response: { output: [{ type: "message", content: [{ type: "output_text", text: "Fallback" }] }] } }));
assert.equal(r.text, "Fallback"); assert.equal(r.finished, true);

// 4. Function call: defer until completed, single dispatch, no dupes, completed fallback
st = newStream();
assert.ok(!consume(st, sse({ type: "response.output_item.added", item: { type: "function_call", id: "fc1", call_id: "c1", name: "find" } })).functionCall);
assert.ok(!consume(st, sse({ type: "response.function_call_arguments.delta", item_id: "fc1", delta: '{"q":' })).functionCall);
assert.ok(!consume(st, sse({ type: "response.function_call_arguments.delta", item_id: "fc1", delta: '"ok"}' })).functionCall);
assert.ok(!consume(st, sse({ type: "response.function_call_arguments.done", item_id: "fc1", arguments: '{"q":"ok"}' })).functionCall);
assert.ok(!consume(st, sse({ type: "response.output_item.done", item: { type: "function_call", id: "fc1", call_id: "c1", name: "find", arguments: '{"q":"ok"}' } })).functionCall);
assert.ok(!consume(st, sse({ type: "response.output_item.done", item: { type: "function_call", id: "fc2", call_id: "c2", name: "two", arguments: "{}" } })).functionCall);
r = consume(st, sse({ type: "response.completed", response: { output: [{ type: "function_call", id: "fc1", call_id: "c1", name: "find", arguments: '{"q":"ok"}' }, { type: "function_call", id: "fc2", call_id: "c2", name: "two", arguments: "{}" }] } }));
assert.equal(r.finished, true); assert.equal(r.invalidTool, true); assert.ok(!r.functionCall);
assert.ok(!consume(st, sse({ type: "response.completed", response: { output: [{ type: "function_call", id: "fc1", call_id: "c1", name: "find", arguments: '{"q":"ok"}' }] } })).functionCall);
st = newStream();
r = consume(st, sse({ type: "response.completed", response: { output: [{ type: "function_call", call_id: "c9", name: "ping", arguments: '{"v":1}' }] } }));
assert.equal(r.functionCall.name, "ping"); assert.equal(r.functionCall.id, "c9"); assert.equal(readArgs(r.functionCall.args).v, 1);

st = newStream();
consume(st, sse({type: "response.output_item.added", item: {type: "function_call", id: "fc1", call_id: "c1", name: "find"}}));
consume(st, sse({type: "response.function_call_arguments.delta", item_id: "fc1", delta: '{"q":'}));
consume(st, sse({type: "response.function_call_arguments.delta", item_id: "fc1", delta: '"ok"}'}));
r = consume(st, sse({type: "response.completed", response: {status: "completed"}}));
assert.equal(r.finished, true); assert.equal(r.functionCall.name, "find"); assert.equal(r.functionCall.id, "c1"); assert.equal(readArgs(r.functionCall.args).q, "ok");

// 5. Invalid streams: truncated tool JSON, corrupt lines, failed/incomplete/error, interruption
st = newStream();
consume(st, sse({ type: "response.output_item.added", item: { type: "function_call", id: "b1", call_id: "cb", name: "bad" } }));
consume(st, sse({ type: "response.function_call_arguments.delta", item_id: "b1", delta: '{"cut":' }));
r = consume(st, sse({ type: "response.completed", response: { output: [{ type: "function_call", id: "b1", call_id: "cb", name: "bad", arguments: '{"cut":' }] } }));
assert.equal(r.finished, true); assert.ok(!r.functionCall);
st = newStream();
for (const line of ["", ": ping", "data: [DONE]", "data: {bad", "garbage"]) assert.equal(isObj(consume(st, line)), true);
assert.equal(consume(st, sse({ type: "response.output_text.delta", delta: "cut" })).text, "cut");
r = finishStream(st); assert.equal(r.finished, true); assert.equal(hasErr(r), true);
st = newStream();
r = consume(st, sse({ type: "response.failed", response: { error: { message: "boom" } } }));
assert.equal(r.finished, true); assert.equal(hasErr(r), true); assert.equal(Object.keys(finishStream(st)).length, 0);
st = newStream();
r = consume(st, sse({ type: "response.incomplete", response: { incomplete_details: { reason: "max_output_tokens" } } }));
assert.equal(r.finished, true); assert.equal(hasErr(r), true);
st = newStream();
r = consume(st, sse({ type: "error", message: "bad req", error: { message: "bad req" } }));
assert.equal(hasErr(r), true);
console.log("test-responses.cjs: all assertions passed");
