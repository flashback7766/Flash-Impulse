"use strict";
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const api = {};
vm.runInNewContext(fs.readFileSync(path.join(__dirname,
    "../dots/.config/quickshell/flash-impulse/modules/ii/bar/windowActions.js"), "utf8"), api);
const target = {address:"0x123abc", pid:47, mapped:true, workspace:{id:2}};
const action = (changes, verb, workspace) => api.command({...target,...changes}, target, verb, workspace);
for (const verb of ["maximize", "fullscreen", "float", "close", "move"]) {
    assert.match(action({}, verb, 3), /window = "address:0x123abc"/);
    for (const bad of [{pid:48},{address:"0x456"},{mapped:false},{hidden:true}])
        assert.equal(action(bad,verb,3), "");
}
assert.match(action({floating:true}, "pin"), /window\.pin/);
assert.equal(action({floating:false}, "pin"), "");
assert.equal(action({pinned:true}, "float"), "");
assert.equal(action({pinned:true}, "move", 1), "");
assert.match(action({}, "move", 100), /workspace = 100, follow = false/);
for (const ws of [2, 0, 101, -1, 1.5, null, "3", "1+2"])
    assert.equal(action({}, "move", ws), "");
for (const bad of [null, {}, {address:"0x123;"}]) assert.equal(api.matches(target, bad), false);
assert.equal(action({}, "unknown"), "");
console.log("Window action targeting and workspace boundaries passed");
