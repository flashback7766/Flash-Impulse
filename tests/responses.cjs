"use strict";
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

const code = fs.readFileSync(path.join(__dirname, "../dots/.config/quickshell/flash-impulse/services/ai/responses.js"), "utf8");
// Normalise values returned by the separate JS realm before strict comparisons.
const deep = (value, expected) => assert.deepEqual(structuredClone(value), expected);
const ctx = vm.createContext({});
vm.runInContext(code, ctx, { filename: "responses.js" });
const { toRequest, newStream, consume, finishStream } = ctx;
for (const fn of [toRequest, newStream, consume, finishStream]) assert.equal(typeof fn, "function");

const sse = (obj) => `data: ${JSON.stringify(obj)}`;
const isObj = (v) => typeof v === "object" && v !== null;
const readText = (c) => (typeof c === "string" ? c : c.map((p) => p.text).join(""));
const hasErr = (r) => typeof r.error === "string" && r.error.length > 0;
const run = (events) => {
  const s = newStream();
  let last = {};
  for (const ev of events) last = consume(s, typeof ev === "string" ? ev : sse(ev));
  return { st: s, last };
};

// 1. toRequest: system, multimodal, parallel tool_calls/tool outputs, parallel_tool_calls=true, temperature
const req = toRequest({
  model: "gpt-5",
  messages: [
    { role: "system", content: "Be concise." },
    { role: "user", content: "Hi" },
    { role: "user", content: [{ type: "text", text: "See img" }, { type: "image_url", image_url: { url: "data:image/png;base64,AA==" } }] },
    { role: "assistant", content: "Sure" },
    { role: "assistant", tool_calls: [
      { id: "c1", type: "function", function: { name: "get_w", arguments: '{"city":"NYC"}' } },
      { id: "c2", type: "function", function: { name: "get_t", arguments: '{"tz":"UTC"}' } },
    ] },
    { role: "tool", tool_call_id: "c1", content: "72F" },
    { role: "tool", tool_call_id: "c2", content: "12:00" },
  ],
  tools: [{ type: "function", function: { name: "get_w", description: "Weather", parameters: { type: "object" } } }],
});
assert.equal(req.model, "gpt-5"); assert.equal(req.stream, true); assert.equal(req.store, false);
assert.equal(req.instructions, "Be concise."); assert.equal(req.parallel_tool_calls, true); assert.equal("temperature" in req, false);
assert.equal(Array.isArray(req.tools) && req.tools.length, 1);
assert.equal(req.tools[0].type, "function"); assert.equal(req.tools[0].name, "get_w");
assert.equal(req.tools[0].description, "Weather"); assert.equal(req.tools[0].strict, false); assert.equal(req.tools[0].parameters.type, "object");
assert.equal(Array.isArray(req.input) && req.input.length, 7);
assert.equal(req.input.some((x) => x.role === "system"), false);
assert.equal(readText(req.input[0].content), "Hi");
assert.equal(req.input[1].content[0].type, "input_text"); assert.equal(req.input[1].content[0].text, "See img");
assert.equal(req.input[1].content[1].type, "input_image"); assert.equal(req.input[1].content[1].image_url, "data:image/png;base64,AA==");
assert.equal(readText(req.input[2].content), "Sure");
deep(req.input[3], { type: "function_call", call_id: "c1", name: "get_w", arguments: '{"city":"NYC"}' });
deep(req.input[4], { type: "function_call", call_id: "c2", name: "get_t", arguments: '{"tz":"UTC"}' });
deep(req.input[5], { type: "function_call_output", call_id: "c1", output: "72F" });
deep(req.input[6], { type: "function_call_output", call_id: "c2", output: "12:00" });
const noTools = toRequest({ model: "gpt-5", messages: [{ role: "user", content: "x" }], temperature: 0.3 });
assert.equal(noTools.temperature, 0.3); assert.equal("parallel_tool_calls" in noTools, false); assert.equal("tools" in noTools, false);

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
assert.equal(consume(st, sse({ type: "response.reasoning_text.delta", delta: " ok" })).reasoning, " ok");
let r = consume(st, sse({ type: "response.completed", response: {
  output: [{ type: "message", content: [{ type: "output_text", text: "Hello" }] }],
  usage: { input_tokens: 10, output_tokens: 5, total_tokens: 15, input_tokens_details: { cached_tokens: 3 }, output_tokens_details: { reasoning_tokens: 2 } },
} }));
assert.equal(r.finished, true); assert.ok(!r.text); assert.ok(!r.functionCalls); assert.ok(!r.functionCall);
deep(r.tokenUsage, { input: 10, output: 5, total: 15, cacheRead: 3, reasoningTokens: 2 });
assert.equal(Object.keys(finishStream(st)).length, 0);

// 3. Fallback text on output_text.done, refusal.done, and response.completed
st = newStream();
assert.equal(consume(st, sse({ type: "response.output_text.done", text: "OnlyDone" })).text, "OnlyDone");
assert.ok(!consume(st, sse({ type: "response.completed", response: { output: [{ type: "message", content: [{ type: "output_text", text: "OnlyDone" }] }] } })).text);
st = newStream();
assert.equal(consume(st, sse({ type: "response.refusal.done", refusal: "Nope" })).text, "Nope");
r = consume(st, sse({ type: "response.completed", response: { output: [{ type: "message", content: [{ type: "refusal", refusal: "Nope" }] }] } }));
assert.equal(r.finished, true); assert.ok(!r.text);
st = newStream();
r = consume(st, sse({ type: "response.completed", response: { output: [{ type: "message", content: [{ type: "output_text", text: "Fallback" }] }] } }));
assert.equal(r.text, "Fallback"); assert.equal(r.finished, true);

// 4. Parallel function calls: defer until completed, reconcile, deduplicate, preserve order/usage/text
st = newStream();
for (const ev of [
  { type: "response.output_item.added", item: { type: "function_call", id: "fc1", call_id: "c1", name: "find", arguments: "", status: "in_progress" } },
  { type: "response.output_item.added", item: { type: "function_call", id: "fc2", call_id: "c2", name: "two", arguments: "", status: "in_progress" } },
  { type: "response.function_call_arguments.delta", item_id: "fc1", delta: '{"q":' },
  { type: "response.function_call_arguments.delta", item_id: "fc2", delta: '{"n":2}' },
  { type: "response.function_call_arguments.delta", item_id: "fc1", delta: '"ok"}' },
  { type: "response.function_call_arguments.done", item_id: "fc1", arguments: '{"q":"ok"}' },
  { type: "response.function_call_arguments.done", item_id: "fc2", arguments: '{"n":2}' },
  { type: "response.output_item.done", item: { type: "function_call", id: "fc1", call_id: "c1", name: "find", arguments: '{"q":"ok"}', status: "completed" } },
  { type: "response.output_item.done", item: { type: "function_call", id: "fc2", call_id: "c2", name: "two", arguments: '{"n":2}', status: "completed" } },
]) {
  const res = consume(st, sse(ev));
  assert.ok(!res.functionCalls); assert.ok(!res.functionCall); assert.ok(!res.finished);
}
r = consume(st, sse({ type: "response.completed", response: {
  status: "completed",
  usage: { input_tokens: 4, output_tokens: 5, total_tokens: 9 },
  output: [
    { type: "message", content: [{ type: "output_text", text: "Running" }] },
    { type: "function_call", id: "fc1", call_id: "c1", name: "find", arguments: '{"q":"ok"}', status: "completed" },
    { type: "function_call", id: "fc2", call_id: "c2", name: "two", arguments: '{"n":2}', status: "completed" },
  ],
} }));
assert.equal(r.finished, true); assert.ok(!r.functionCall); assert.equal(r.text, "Running"); assert.equal(r.tokenUsage.total, 9);
deep(r.functionCalls, [{ name: "find", id: "c1", args: { q: "ok" } }, { name: "two", id: "c2", args: { n: 2 } }]);
assert.equal(Object.keys(consume(st, sse({ type: "response.completed", response: { output: [{ type: "function_call", id: "fc1", call_id: "c1", name: "find", arguments: '{"q":"ok"}' }] } }))).length, 0);

// 4b. Final response.output only (multiple calls, omitted item id)
r = run([{ type: "response.completed", response: { output: [
  { type: "function_call", call_id: "c9", name: "ping", arguments: '{"v":1}' },
  { type: "function_call", id: "fc10", call_id: "c10", name: "pong", arguments: "{}" },
] } }]).last;
assert.equal(r.finished, true); assert.ok(!r.functionCall);
deep(r.functionCalls, [{ name: "ping", id: "c9", args: { v: 1 } }, { name: "pong", id: "c10", args: {} }]);

// 4c. Streamed only (response.completed without output array)
r = run([
  { type: "response.output_item.added", item: { type: "function_call", id: "fc1", call_id: "c1", name: "find" } },
  { type: "response.output_item.added", item: { type: "function_call", id: "fc2", call_id: "c2", name: "calc" } },
  { type: "response.function_call_arguments.delta", item_id: "fc1", delta: '{"q":' },
  { type: "response.function_call_arguments.delta", item_id: "fc2", delta: '{"x":3}' },
  { type: "response.function_call_arguments.delta", item_id: "fc1", delta: '"ok"}' },
  { type: "response.completed", response: { status: "completed" } },
]).last;
assert.equal(r.finished, true);
deep(r.functionCalls, [{ name: "find", id: "c1", args: { q: "ok" } }, { name: "calc", id: "c2", args: { x: 3 } }]);

// 4d. Reconcile id-only added -> done adds call_id -> completed matches by call_id only + adds second call
r = run([
  { type: "response.output_item.added", item: { type: "function_call", id: "fc1", name: "one", status: "in_progress" } },
  { type: "response.function_call_arguments.delta", item_id: "fc1", delta: '{"a":1}' },
  { type: "response.output_item.done", item: { type: "function_call", id: "fc1", call_id: "c1", name: "one", arguments: '{"a":1}' } },
  { type: "response.completed", response: { output: [
    { type: "function_call", call_id: "c1", name: "one", arguments: '{"a":1}' },
    { type: "function_call", id: "fc2", call_id: "c2", name: "two", arguments: '{"b":2}' },
  ] } },
]).last;
assert.equal(r.finished, true);
deep(r.functionCalls, [{ name: "one", id: "c1", args: { a: 1 } }, { name: "two", id: "c2", args: { b: 2 } }]);

// 4e. Out-of-order streaming + identical duplicate in response.completed.output -> canonical order, no dupes
r = run([
  { type: "response.output_item.added", item: { type: "function_call", id: "fc2", call_id: "c2", name: "second" } },
  { type: "response.output_item.added", item: { type: "function_call", id: "fc1", call_id: "c1", name: "first" } },
  { type: "response.completed", response: { output: [
    { type: "function_call", id: "fc1", call_id: "c1", name: "first", arguments: "{}" },
    { type: "function_call", id: "fc1", call_id: "c1", name: "first", arguments: "{}" },
    { type: "function_call", id: "fc2", call_id: "c2", name: "second", arguments: "{}" },
  ] } },
]).last;
assert.equal(r.finished, true);
deep(r.functionCalls, [{ name: "first", id: "c1", args: {} }, { name: "second", id: "c2", args: {} }]);

// 5. Conflicting and bad streams -> invalidTool: true
const badStreams = [
  // Same item id, conflicting call_id
  [
    { type: "response.output_item.added", item: { type: "function_call", id: "fc1", call_id: "c1", name: "f" } },
    { type: "response.output_item.done", item: { type: "function_call", id: "fc1", call_id: "c2", name: "f", arguments: "{}" } },
    { type: "response.completed", response: { status: "completed" } },
  ],
  // Same call_id, conflicting item id in completed output
  [
    { type: "response.completed", response: { output: [
      { type: "function_call", id: "fc1", call_id: "c1", name: "f", arguments: "{}" },
      { type: "function_call", id: "fc2", call_id: "c1", name: "f", arguments: "{}" },
    ] } },
  ],
  // Same id/call_id, conflicting name
  [
    { type: "response.output_item.added", item: { type: "function_call", id: "fc1", call_id: "c1", name: "f1" } },
    { type: "response.completed", response: { output: [{ type: "function_call", id: "fc1", call_id: "c1", name: "f2", arguments: "{}" }] } },
  ],
  // Conflicting arguments between delta and arguments.done
  [
    { type: "response.output_item.added", item: { type: "function_call", id: "fc1", call_id: "c1", name: "f" } },
    { type: "response.function_call_arguments.delta", item_id: "fc1", delta: '{"a":1}' },
    { type: "response.function_call_arguments.done", item_id: "fc1", arguments: '{"a":2}' },
    { type: "response.completed", response: { status: "completed" } },
  ],
  // Conflicting arguments between streamed and completed output
  [
    { type: "response.output_item.added", item: { type: "function_call", id: "fc1", call_id: "c1", name: "f" } },
    { type: "response.function_call_arguments.delta", item_id: "fc1", delta: '{"a":1}' },
    { type: "response.completed", response: { output: [{ type: "function_call", id: "fc1", call_id: "c1", name: "f", arguments: '{"a":2}' }] } },
  ],
  // Delta arriving after arguments.done
  [
    { type: "response.output_item.added", item: { type: "function_call", id: "fc1", call_id: "c1", name: "f" } },
    { type: "response.function_call_arguments.done", item_id: "fc1", arguments: '{"a":1}' },
    { type: "response.function_call_arguments.delta", item_id: "fc1", delta: "x" },
    { type: "response.completed", response: { status: "completed" } },
  ],
  // Orphan arguments.delta for undeclared item_id alongside valid call
  [
    { type: "response.function_call_arguments.delta", item_id: "ghost", delta: "{}" },
    { type: "response.completed", response: { output: [{ type: "function_call", id: "fc1", call_id: "c1", name: "f", arguments: "{}" }] } },
  ],
  // Missing item_id on arguments.delta
  [
    { type: "response.function_call_arguments.delta", delta: "{}" },
    { type: "response.completed", response: { status: "completed" } },
  ],
  // Function call item missing both id and call_id
  [
    { type: "response.completed", response: { output: [{ type: "function_call", name: "f", arguments: "{}" }] } },
  ],
  // Conflicting terminal status (incomplete -> completed)
  [
    { type: "response.output_item.done", item: { type: "function_call", id: "fc1", call_id: "c1", name: "f", arguments: "{}", status: "incomplete" } },
    { type: "response.completed", response: { output: [{ type: "function_call", id: "fc1", call_id: "c1", name: "f", arguments: "{}", status: "completed" }] } },
  ],
];
for (const events of badStreams) {
  r = run(events).last;
  assert.equal(r.finished, true); assert.equal(r.invalidTool, true); assert.ok(!r.functionCalls);
}
// Corrupt SSE JSON line with tool call -> invalidTool: true (preserves usage)
r = run([
  "data: {bad",
  { type: "response.completed", response: {
    usage: { input_tokens: 1, output_tokens: 3, total_tokens: 4 },
    output: [{ type: "function_call", id: "fc1", call_id: "c1", name: "f", arguments: "{}" }],
  } },
]).last;
assert.equal(r.finished, true); assert.equal(r.invalidTool, true); assert.ok(!r.functionCalls); assert.equal(r.tokenUsage.total, 4);

// 6. Malformed & incomplete calls -> rejected with error, never partially dispatched
const incompleteCalls = [
  // Truncated JSON arguments
  [
    { type: "response.output_item.added", item: { type: "function_call", id: "b1", call_id: "cb", name: "bad" } },
    { type: "response.function_call_arguments.delta", item_id: "b1", delta: '{"cut":' },
    { type: "response.completed", response: { output: [{ type: "function_call", id: "b1", call_id: "cb", name: "bad", arguments: '{"cut":' }] } },
  ],
  // Non-object JSON arguments (array, null, number, string)
  [{ type: "response.completed", response: { output: [{ type: "function_call", call_id: "c1", name: "f", arguments: "[1,2]" }] } }],
  [{ type: "response.completed", response: { output: [{ type: "function_call", call_id: "c1", name: "f", arguments: "null" }] } }],
  [{ type: "response.completed", response: { output: [{ type: "function_call", call_id: "c1", name: "f", arguments: "42" }] } }],
  [{ type: "response.completed", response: { output: [{ type: "function_call", call_id: "c1", name: "f", arguments: '"str"' }] } }],
  // Missing call_id (id only)
  [{ type: "response.completed", response: { output: [{ type: "function_call", id: "fc1", name: "f", arguments: "{}" }] } }],
  // Missing name
  [{ type: "response.completed", response: { output: [{ type: "function_call", id: "fc1", call_id: "c1", arguments: "{}" }] } }],
  // Incomplete or in_progress status
  [{ type: "response.completed", response: { output: [{ type: "function_call", id: "fc1", call_id: "c1", name: "f", arguments: "{}", status: "incomplete" }] } }],
  [
    { type: "response.output_item.added", item: { type: "function_call", id: "fc1", call_id: "c1", name: "f", status: "in_progress" } },
    { type: "response.function_call_arguments.delta", item_id: "fc1", delta: "{}" },
    { type: "response.completed", response: { status: "completed" } },
  ],
  // Mixed batch: 1 valid call + 1 incomplete call rejects entire batch
  [{ type: "response.completed", response: { output: [
    { type: "function_call", id: "fc1", call_id: "c1", name: "ok", arguments: '{"a":1}', status: "completed" },
    { type: "function_call", id: "fc2", call_id: "c2", name: "bad", arguments: '{"cut":', status: "completed" },
  ] } }],
];
for (const events of incompleteCalls) {
  r = run(events).last;
  assert.equal(r.finished, true); assert.equal(hasErr(r), true); assert.ok(!r.functionCalls);
}

// 7. Errors, corrupt text lines, and stream interruption
st = newStream();
for (const line of ["", ": ping", "data: [DONE]", "data: {bad", "garbage"]) assert.equal(isObj(consume(st, line)), true);
assert.equal(consume(st, sse({ type: "response.output_text.delta", delta: "cut" })).text, "cut");
r = finishStream(st); assert.equal(r.finished, true); assert.equal(hasErr(r), true);

st = newStream();
consume(st, sse({ type: "response.output_item.done", item: { type: "function_call", id: "fc1", call_id: "c1", name: "f", arguments: "{}" } }));
r = finishStream(st); assert.equal(r.finished, true); assert.equal(hasErr(r), true); assert.ok(!r.functionCalls);

for (const term of [
  { type: "response.failed", response: { error: { message: "boom" } } },
  { type: "response.incomplete", response: { incomplete_details: { reason: "max_output_tokens" } } },
  { type: "response.cancelled", response: {} },
  { type: "error", message: "bad req", error: { message: "bad req" } },
  { type: "response.completed", response: { status: "failed", error: { message: "nope" } } },
]) {
  const res = run([
    { type: "response.output_item.done", item: { type: "function_call", id: "fc1", call_id: "c1", name: "f", arguments: "{}" } },
    term,
  ]);
  assert.equal(res.last.finished, true); assert.equal(hasErr(res.last), true); assert.ok(!res.last.functionCalls);
  assert.equal(Object.keys(finishStream(res.st)).length, 0);
}

console.log("test-responses.cjs: all assertions passed");
