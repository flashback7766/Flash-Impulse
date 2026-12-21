"use strict";

const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

const source = fs.readFileSync(path.join(__dirname, "../dots/.config/quickshell/flash-impulse/services/clockVisibility.js"), "utf8");
const context = vm.createContext({});
const api = vm.runInContext(
    source + "\n;({ intersects: intersects, onScreen, unobstructed, windowShapes })",
    context,
    { filename: "clockVisibility.js" }
);
const { intersects, onScreen, unobstructed, windowShapes } = api;

let passed = 0;
function test(name, fn) {
    fn();
    passed++;
    console.log("ok - " + name);
}

const monitors = [
    {
        name: "DP-1", x: -1920, y: 0, width: 1920, height: 1080, scale: 1, transform: 0,
        activeWorkspace: { id: 1, name: "1", address: "0x1" },
        specialWorkspace: { name: "", address: "0x0" }
    },
    {
        name: "DP-2", x: 0, y: -200, width: 2560, height: 1440, scale: 2, transform: 1,
        activeWorkspace: { id: 2, name: "2", address: "0x2" },
        specialWorkspace: { name: "special:scratch", address: "0xabc" }
    }
];
// DP-2 is rotated 90 degrees: logical size is 720 x 1280.

function win(overrides) {
    return Object.assign({
        at: [-100, 100], size: [200, 100],
        mapped: true, hidden: false, pinned: false,
        workspace: { id: 1, name: "1", address: "0x1" }
    }, overrides);
}

test("intersects uses positive area and rejects invalid boxes", () => {
    assert.equal(intersects({ x: 0, y: 0, w: 10, h: 10 }, { x: 5, y: 5, w: 10, h: 10 }), true);
    assert.equal(intersects({ x: 0, y: 0, w: 10, h: 10 }, { x: 10, y: 0, w: 10, h: 10 }), false);
    assert.equal(intersects({ x: 0, y: 0, w: 0, h: 10 }, { x: 0, y: 0, w: 10, h: 10 }), false);
    assert.equal(intersects({ x: 0, y: 0, w: -1, h: 10 }, { x: 0, y: 0, w: 10, h: 10 }), false);
    assert.equal(intersects(null, { x: 0, y: 0, w: 10, h: 10 }), false);
});

test("onScreen accepts active clients on negative-origin monitors", () => {
    assert.equal(onScreen(win(), monitors), true);
});

test("onScreen rejects hidden, unmapped, inactive, and off-screen clients", () => {
    assert.equal(onScreen(win({ hidden: true }), monitors), false);
    assert.equal(onScreen(win({ mapped: false }), monitors), false);
    assert.equal(onScreen(win({ workspace: { id: 9, name: "9" } }), monitors), false);
    assert.equal(onScreen(win({ at: [-3000, 0], size: [100, 100] }), monitors), false);
});

test("onScreen handles adjacent monitor floating overlap by workspace, not geometry alone", () => {
    const floating = win({
        at: [-50, -100], size: [200, 200],
        workspace: { id: 2, name: "2", address: "0x2" }
    });
    assert.equal(onScreen(floating, monitors), true);
    assert.equal(onScreen(win({ at: [-50, -100], size: [200, 200] }), monitors), true);
    assert.equal(onScreen(win({
        at: [-50, -100], size: [200, 200],
        workspace: { id: 9, name: "9" }
    }), monitors), false);
});

test("onScreen matches pinned special workspace by name/address without id", () => {
    const specialByName = win({
        pinned: true,
        at: [0, -100], size: [200, 100],
        workspace: { name: "special:scratch", address: "0xdef" }
    });
    assert.equal(onScreen(specialByName, monitors), true);

    const specialByAddress = win({
        pinned: true,
        at: [0, -100], size: [200, 100],
        workspace: { name: "special:other-name", address: "0xabc" }
    });
    assert.equal(onScreen(specialByAddress, monitors), true);

    const hiddenSpecial = win({
        pinned: true,
        at: [0, -100], size: [200, 100],
        workspace: { name: "special:hidden", address: "0x999" }
    });
    assert.equal(onScreen(hiddenSpecial, monitors), false);
});

test("onScreen uses transformed/scaled logical monitor bounds", () => {
    // DP-2 logical rect is x 0..720, y -200..1080 after 90deg transform and scale 2.
    const inside = win({
        at: [700, 1000], size: [20, 80],
        workspace: { id: 2, name: "2" }
    });
    assert.equal(onScreen(inside, monitors), true);
    const outside = win({
        at: [800, 100], size: [20, 80],
        workspace: { id: 2, name: "2" }
    });
    assert.equal(onScreen(outside, monitors), false);
});

test("unobstructed handles unknown outputs and invalid geometry", () => {
    assert.equal(unobstructed({ x: 0, y: 0, w: 10, h: 10 }, "nope", monitors, [], {}), false);
    assert.equal(unobstructed({ x: 0, y: 0, w: 0, h: 10 }, "DP-1", monitors, [], {}), false);
    assert.equal(unobstructed({ x: 0, y: 0, w: 10, h: 10 }, "DP-1", [], [], {}), false);
    const badMonitor = [Object.assign({}, monitors[0], { scale: 0 })];
    assert.equal(unobstructed({ x: 0, y: 0, w: 10, h: 10 }, "DP-1", badMonitor, [], {}), false);
});

test("unobstructed converts local box to global logical coordinates", () => {
    const layer = {
        "DP-1": {
            levels: {
                0: [], 1: [], 2: [{ x: -1910, y: 10, w: 20, h: 20, namespace: "panel" }], 3: []
            }
        }
    };
    assert.equal(unobstructed({ x: 10, y: 10, w: 20, h: 20 }, "DP-1", monitors, [], layer), false);
    assert.equal(unobstructed({ x: 100, y: 10, w: 20, h: 20 }, "DP-1", monitors, [], layer), true);
});

test("unobstructed ignores background, transparent overlay, bar, and quickshell:popup", () => {
    const layers = {
        "DP-1": {
            levels: {
                0: [{ x: -1920, y: 0, w: 1920, h: 1080, namespace: "hyprpaper" }],
                1: [{ x: -1920, y: 0, w: 1920, h: 1080, namespace: "quickshell:background" }],
                2: [
                    { x: -1920, y: 0, w: 1920, h: 1080, namespace: "quickshell:overlay" },
                    { x: -1920, y: 0, w: 1920, h: 1080, namespace: "some:transparent-overlay", opacity: 0 },
                    { x: -1920, y: 0, w: 1920, h: 30, namespace: "quickshell:bar" },
                    { x: -1920, y: 0, w: 1920, h: 30, namespace: "waybar" }
                ],
                3: [
                    { x: 0, y: 0, w: 400, h: 400, namespace: "quickshell:popup" },
                    { x: -1820, y: 100, w: 100, h: 100, namespace: "quickshell:notification" }
                ]
            }
        }
    };
    assert.equal(unobstructed({ x: 10, y: 10, w: 100, h: 100 }, "DP-1", monitors, [], layers), false);
    assert.equal(unobstructed({ x: 10, y: 10, w: 50, h: 50 }, "DP-1", monitors, [], layers), true);
});

test("unobstructed ignores hidden/unmapped/inactive windows and catches adjacent floating overlap", () => {
    const floating = win({
        at: [-50, -100], size: [200, 200],
        workspace: { id: 2, name: "2", address: "0x2" }
    });
    // Clock on DP-2 at global (10, -150): local (10, 50).
    assert.equal(unobstructed({ x: 10, y: 50, w: 100, h: 100 }, "DP-2", monitors, [floating], {}), false);
    assert.equal(unobstructed({ x: 10, y: 50, w: 100, h: 100 }, "DP-2", monitors,
        [Object.assign({}, floating, { workspace: { id: 9, name: "9" } })], {}), true);
    assert.equal(unobstructed({ x: 10, y: 50, w: 100, h: 100 }, "DP-2", monitors,
        [Object.assign({}, floating, { hidden: true })], {}), true);
    assert.equal(unobstructed({ x: 10, y: 50, w: 100, h: 100 }, "DP-2", monitors,
        [Object.assign({}, floating, { mapped: false })], {}), true);
});

test("unobstructed ignores other outputs' layers and uses target output layers", () => {
    const layers = {
        "DP-2": { levels: { 2: [{ x: 0, y: -200, w: 720, h: 1280, namespace: "panel" }] } }
    };
    assert.equal(unobstructed({ x: 0, y: 0, w: 10, h: 10 }, "DP-1", monitors, [], layers), true);
    assert.equal(unobstructed({ x: 0, y: 0, w: 10, h: 10 }, "DP-2", monitors, [], layers), false);
});

test("lock silhouettes contain only clipped output geometry, including rotated and scaled displays", () => {
    const client = win({ title: "private path", class: "secret", address: "0xff", floating: true });
    const shapes = windowShapes(monitors, [client]);
    assert.deepEqual(JSON.parse(JSON.stringify(shapes)), [
        { output: "DP-1", box: { x: 1820, y: 100, w: 100, h: 100 }, full: false },
        { output: "DP-2", box: { x: 0, y: 300, w: 100, h: 100 }, full: false }
    ]);
    assert.equal(client.at[0], -100);
});

test("a hidden, unmapped, transparent, invalid or off-workspace client never needs a reveal", () => {
    const hidden = [{ hidden: true }, { mapped: false }, { opacity: 0 }, { size: [0, 12] },
        { at: [Infinity, 1] }, { workspace: { id: 777 } },
        { workspace: { name: "special:hidden" }, pinned: true }].map(win);
    assert.equal(windowShapes(monitors, hidden).length, 0);
    assert.equal(windowShapes(monitors, [win({ workspace: { id: 777 }, pinned: true })]).length, 2);
    assert.equal(windowShapes(monitors, [win({ workspace: { name: "special:scratch" } })]).length, 2);
    assert.equal(windowShapes([], [win()]).length, 0);
});

test("fullscreen and completely occluded clients produce one surface per output", () => {
    const back = win({ at: [18, 30], size: [200, 100], focusHistoryID: 2 });
    const front = win({ at: [0, -200], size: [720, 1280], focusHistoryID: 0 });
    const shapes = windowShapes(monitors, [back, front, front]);
    assert.equal(shapes.length, 1);
    assert.equal(shapes[0].output, "DP-2");
    assert.equal(shapes[0].full, true);
    const layer = { x: 0, y: -200, w: 720, h: 1280, namespace: "quickshell:lockReveal" };
    assert.equal(unobstructed({ x: 10, y: 10, w: 15, h: 15 }, "DP-2", monitors, [],
        { "DP-2": { levels: { 3: [layer] } } }), true);
});

console.log("All " + passed + " tests passed");
