const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");
const traffic = {};
vm.runInNewContext(fs.readFileSync(__dirname + "/../dots/.config/quickshell/flash-impulse/services/resources/NetworkTraffic.js", "utf8"), traffic);
const {parseCounters, defaultDevice, sample} = traffic;

const routes = [
    "Iface Destination Gateway Flags RefCnt Use Metric Mask",
    "lo 00000000 00000000 0001 0 0 0 00000000",
    "wlan0 00000000 0100000A 0003 0 0 600 00000000",
    "bad 00000000 00000000 0201 0 0 0 00000000",
    "down 00000000 00000000 0000 0 0 0 00000000",
    "wg-test 00000000 00000000 0001 0 0 20 00000000",
    "local 00000000 00000000 0001 0 0 1 000000FF"
].join("\n");
assert.equal(defaultDevice(routes, false), "wg-test");
assert.equal(defaultDevice("", false), "");
const zero = "0".repeat(32);
assert.equal(defaultDevice([zero, "00", zero, "00", zero, "00000100", "0", "0", "00000001", "wlan0"].join(" "), true), "wlan0");
const text = " lo: 100 1 0 0 0 0 0 0 200 2 0 0 0 0 0 0\n wg-test: 5234567899 3 0 0 0 0 0 0 89 1 0 0 0 0 0 0\n";
const counters = parseCounters(text, "wg-test");
assert.equal(counters.rx, 5234567899);
assert.equal(counters.tx, 89);
assert.equal(parseCounters(text, "wg"), null);
assert.equal(parseCounters(text.replace("5234567899", "n/a"), "wg-test"), null);
assert.equal(parseCounters(" wg-test: 20 3", "wg-test"), null);

const first = sample(null, "wg-test", counters, 100, 5000);
assert.equal(first.down, undefined);
const next = {rx: counters.rx + 7500, tx: counters.tx + 1500};
const rates = sample(first, "wg-test", next, 1600, 5000);
assert.equal(rates.down, 5000);
assert.equal(rates.up, 1000);
assert.equal(sample(rates, "wg-test", next, 2600, 5000).down, 0);
assert.equal(sample(rates, "wlan0", next, 2600, 5000).up, undefined);
assert.equal(sample(rates, "wg-test", counters, 2600, 5000).up, undefined);
assert.equal(sample(rates, "wg-test", next, 26000, 5000).down, undefined);
assert.equal(sample(rates, "wg-test", next, 1600, 5000).down, undefined);
assert.equal(sample(rates, "", null, 2600, 5000), null);
assert.equal(traffic.linkLabel("wlp2s0", ""), "WIFI");
assert.equal(traffic.linkLabel("office", " office: 0000"), "WIFI");
assert.equal(traffic.linkLabel("enp1s0", ""), "ETH");
assert.equal(traffic.linkLabel("wg0", ""), "VPN");
console.log("Network selection and traffic rates passed");
