"use strict";
const assert = require("node:assert/strict");
const path = require("node:path");
const fs = require("node:fs");
const vm = require("node:vm");
const api = {};
vm.runInNewContext(fs.readFileSync(path.join(__dirname,
    "../dots/.config/quickshell/flash-impulse/services/audioGraph.js"), "utf8"), api);

const flat = JSON.parse(api.graph({}));
assert.equal(flat["capture.props"]["filter.smart"], true);
assert.equal(flat["capture.props"]["node.name"], "effect_input.flash_impulse");
assert.equal(flat["playback.props"]["node.passive"], true);
// A node can be missing mid-removal. The EQ must never appear as a
// selectable output or an app, and a new snapshot must drop closed streams.
const speaker = {audio: {}, isSink: true, isStream: false, name: "speaker"};
const mic = {audio: {}, isSink: false, isStream: false, name: "mic"};
const player = {audio: {}, isSink: true, isStream: true, name: "player"};
const recorder = {audio: {}, isSink: false, isStream: true, name: "recorder"};
const mixer = api.mixerNodes([
    null, speaker, undefined, {audio: null, isSink: true}, mic, player, recorder,
    {...speaker, name: flat["capture.props"]["node.name"]},
    {...player, name: flat["playback.props"]["node.name"]}
]);
assert.deepEqual([...mixer.outputDevices], [speaker]);
assert.deepEqual([...mixer.inputDevices], [mic]);
assert.deepEqual([...mixer.outputAppNodes], [player]);
assert.deepEqual([...mixer.inputAppNodes], [recorder]);
assert.equal(api.mixerNodes([speaker, mic]).outputAppNodes.length, 0);
for (const group of Object.values(api.mixerNodes(undefined))) assert.deepEqual([...group], []);

const graph = flat["filter.graph"];
assert.deepEqual(graph.inputs, ["l0:In", "r0:In"]);
assert.deepEqual(graph.outputs, ["mixL:Out", "mixR:Out"]);
assert.equal(graph.nodes.length, 24);
const nodes = Object.fromEntries(graph.nodes.map(n => [n.name, n]));
const links = new Map(graph.links.map(l => [l.input,l.output]));
assert.equal(links.size, 26);
const frequencies = [31,62,125,250,500,1000,2000,4000,8000,16000];
for (const [side, other] of [["L","R"],["R","L"]]) {
    const prefix = side.toLowerCase();
    frequencies.forEach((freq,i) => {
        const eq = nodes[prefix+i];
        assert.equal(eq.control.Freq, freq);
        assert.equal(eq.control.Gain, 0);
        if (i > 0) assert.equal(links.get(prefix+i+":In"),prefix+(i-1)+":Out");
    });
    assert.equal(links.get("mix"+side+":In 1"),prefix+"9:Out");
    assert.equal(links.get("mix"+other+":In 2"),prefix+"9:Out");
    assert.equal(links.get("delay"+side+":In"),prefix+"9:Out");
    assert.equal(links.get("mix"+other+":In 3"),"delay"+side+":Out");
    assert.equal(nodes["delay"+side].control["Delay (s)"], side === "L" ? 0.013 : 0.019);
    assert.deepEqual(nodes["mix"+side].control, {"Gain 1":1, "Gain 2":0, "Gain 3":0});
}
const mono = api.controls({stereo:0,room:85}).mix;
assert.deepEqual(Object.values(mono),[0.5,0.5,0]);
assert.deepEqual(Array.from(api.controls({bands:[90,-90,NaN,Infinity,null,"12"]}).bands),
    [12,-12,0,0,0,0,0,0,0,0]);
assert.equal(api.graph({stereo:NaN,room:"oops",bands:null}),api.graph({}));

// In-place SPA updates must agree with startup even when stereo width,
// delay mix and headroom change at the same time.
for (const opts of [{}, {room:100}, {bands:[0,0,1,-6,5,1],stereo:160,room:30},
                    {bands:frequencies.map(()=>12), stereo:1000,room:400}]) {
    const values = JSON.parse(api.graph(opts))["filter.graph"].nodes;
    const fields = [...api.params(opts).matchAll(/"([^"]+)" (-?\d+\.\d+)/g)];
    assert.equal(fields.length,26);
    for (const [,key,num] of fields) {
        const [name,prop] = key.split(":");
        const expected = values.find(n=>n.name===name).control[prop];
        assert.ok(Math.abs(Number(num)-expected) < 0.00001,key);
    }
    const mix = api.controls(opts).mix;
    assert.ok(Object.values(mix).reduce((sum,n)=>sum+Math.abs(n),0) <= 1.00001);
    assert.ok(mix["Gain 1"] > 0.04, "A broad boost should not mute the output");
}
console.log("Mixer lists, stereo graph, headroom and live parameter updates passed");
