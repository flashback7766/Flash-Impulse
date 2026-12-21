"use strict";
const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");
const path = require("node:path");
const context = vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(__dirname, "../dots/.config/quickshell/flash-impulse/services/ai/toolOutput.js"), "utf8"), context);
const state = {};
const clean = text => context.scrub(state, text);
for (const line of [
  "Authorization: Bearer EXAMPLE", "4  export MY_API_KEY=EXAMPLE", "key --token EXAMPLE",
  "https://user:EXAMPLE@host.local:8080/path", "  'password': 'EXAMPLE with spaces'",
  "Cookie: Example=EXAMPLE", "https://example.org/?access_token=EXAMPLE",
  "APP_SECRET=EXAMPLE", "sk-EXAMPLE12345678910111213141516"
]) {
  assert.ok(!clean(line).includes("EXAMPLE"), line);
  assert.ok(clean(line).includes("[redacted]"));
}
for (const line of ["-----BEGIN OPENSSH PRIVATE KEY-----", "dummy data", "-----END OPENSSH PRIVATE KEY-----"]) {
  assert.equal(clean(line), "[redacted]");
}
for (const line of ["CPU 33%", "total 5", "Read token count", "localhost:5000", ""]) assert.equal(clean(line), line);
console.log("Diagnostic output privacy passed");
