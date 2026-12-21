"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");

const source = fs.readFileSync(path.join(__dirname, "../dots/.config/quickshell/flash-impulse/modules/ii/background/desktop/keys.js"), "utf8");
assert.ok(!/\.pragma/.test(source), "keys.js must not contain .pragma");
const encode = new Function(source + "\nreturn encode;")();

const Qt = {
    Key_Escape: 0x01000000,
    Key_Tab: 0x01000001,
    Key_Backtab: 0x01000002,
    Key_Backspace: 0x01000003,
    Key_Return: 0x01000004,
    Key_Enter: 0x01000005,
    Key_Insert: 0x01000006,
    Key_Delete: 0x01000007,
    Key_Home: 0x01000010,
    Key_End: 0x01000011,
    Key_Left: 0x01000012,
    Key_Up: 0x01000013,
    Key_Right: 0x01000014,
    Key_Down: 0x01000015,
    Key_PageUp: 0x01000016,
    Key_PageDown: 0x01000017,
    Key_F1: 0x01000030,
    Key_F2: 0x01000031,
    Key_F3: 0x01000032,
    Key_F4: 0x01000033,
    Key_F5: 0x01000034,
    Key_F6: 0x01000035,
    Key_F7: 0x01000036,
    Key_F8: 0x01000037,
    Key_F9: 0x01000038,
    Key_F10: 0x01000039,
    Key_F11: 0x0100003a,
    Key_F12: 0x0100003b,
    Key_Shift: 0x01000020,
    ShiftModifier: 0x02000000,
    ControlModifier: 0x04000000,
    AltModifier: 0x08000000,
    MetaModifier: 0x10000000,
    KeypadModifier: 0x20000000
};

const ESC = "\x1b";
const SHIFT = Qt.ShiftModifier;
const CTRL = Qt.ControlModifier;
const ALT = Qt.AltModifier;

function ev(key, text, modifiers) {
    return { key: key, text: text || "", modifiers: modifiers || 0 };
}

test("normal-mode arrows, home/end", () => {
    assert.equal(encode(ev(Qt.Key_Up), Qt), ESC + "[A");
    assert.equal(encode(ev(Qt.Key_Down), Qt), ESC + "[B");
    assert.equal(encode(ev(Qt.Key_Right), Qt), ESC + "[C");
    assert.equal(encode(ev(Qt.Key_Left), Qt), ESC + "[D");
    assert.equal(encode(ev(Qt.Key_Home), Qt), ESC + "[H");
    assert.equal(encode(ev(Qt.Key_End), Qt), ESC + "[F");
});

test("arrows with shift/ctrl/alt modifiers", () => {
    assert.equal(encode(ev(Qt.Key_Left, "", SHIFT), Qt), ESC + "[1;2D");
    assert.equal(encode(ev(Qt.Key_Left, "", CTRL), Qt), ESC + "[1;5D");
    assert.equal(encode(ev(Qt.Key_Right, "", SHIFT | CTRL), Qt), ESC + "[1;6C");
    assert.equal(encode(ev(Qt.Key_Up, "", ALT), Qt), ESC + "[1;3A");
    assert.equal(encode(ev(Qt.Key_Up, "", SHIFT | CTRL | ALT), Qt), ESC + "[1;8A");
    assert.equal(encode(ev(Qt.Key_Home, "", CTRL), Qt), ESC + "[1;5H");
    assert.equal(encode(ev(Qt.Key_End, "", SHIFT), Qt), ESC + "[1;2F");
});

test("insert/delete/page keys", () => {
    assert.equal(encode(ev(Qt.Key_Insert), Qt), ESC + "[2~");
    assert.equal(encode(ev(Qt.Key_Delete), Qt), ESC + "[3~");
    assert.equal(encode(ev(Qt.Key_PageUp), Qt), ESC + "[5~");
    assert.equal(encode(ev(Qt.Key_PageDown), Qt), ESC + "[6~");
    assert.equal(encode(ev(Qt.Key_Delete, "", CTRL), Qt), ESC + "[3;5~");
    assert.equal(encode(ev(Qt.Key_PageUp, "", SHIFT), Qt), ESC + "[5;2~");
});

test("F1-F12", () => {
    const expected = {
        Key_F1: ESC + "OP",
        Key_F2: ESC + "OQ",
        Key_F3: ESC + "OR",
        Key_F4: ESC + "OS",
        Key_F5: ESC + "[15~",
        Key_F6: ESC + "[17~",
        Key_F7: ESC + "[18~",
        Key_F8: ESC + "[19~",
        Key_F9: ESC + "[20~",
        Key_F10: ESC + "[21~",
        Key_F11: ESC + "[23~",
        Key_F12: ESC + "[24~"
    };
    for (const [name, seq] of Object.entries(expected)) {
        assert.equal(encode(ev(Qt[name]), Qt), seq, name);
    }
    assert.equal(encode(ev(Qt.Key_F1, "", CTRL), Qt), ESC + "[1;5P");
    assert.equal(encode(ev(Qt.Key_F5, "", SHIFT), Qt), ESC + "[15;2~");
});

test("basic control keys", () => {
    assert.equal(encode(ev(Qt.Key_Return), Qt), "\r");
    assert.equal(encode(ev(Qt.Key_Enter), Qt), "\r");
    assert.equal(encode(ev(Qt.Key_Tab), Qt), "\t");
    assert.equal(encode(ev(Qt.Key_Backspace), Qt), "\x7f");
    assert.equal(encode(ev(Qt.Key_Escape), Qt), ESC);
});

test("backtab and shift+tab", () => {
    assert.equal(encode(ev(Qt.Key_Backtab), Qt), ESC + "[Z");
    assert.equal(encode(ev(Qt.Key_Backtab, "", SHIFT), Qt), ESC + "[Z");
    assert.equal(encode(ev(Qt.Key_Tab, "", SHIFT), Qt), ESC + "[Z");
});

test("ctrl characters", () => {
    assert.equal(encode(ev(0x41, "", CTRL), Qt), "\x01");
    assert.equal(encode(ev(0x43, "", CTRL), Qt), "\x03");
    assert.equal(encode(ev(0x5a, "", CTRL), Qt), "\x1a");
    assert.equal(encode(ev(0x61, "", CTRL), Qt), "\x01");
    assert.equal(encode(ev(0x20, "", CTRL), Qt), "\x00");
    assert.equal(encode(ev(0x40, "", CTRL | SHIFT), Qt), "\x00");
    assert.equal(encode(ev(0x5b, "", CTRL), Qt), ESC);
    assert.equal(encode(ev(0x5c, "", CTRL), Qt), "\x1c");
    assert.equal(encode(ev(0x5d, "", CTRL), Qt), "\x1d");
    assert.equal(encode(ev(0x5e, "", CTRL), Qt), "\x1e");
    assert.equal(encode(ev(0x5f, "", CTRL), Qt), "\x1f");
    assert.equal(encode(ev(0x3f, "", CTRL), Qt), "\x7f");
    assert.equal(encode(ev(0x43, "", CTRL | SHIFT), Qt), "\x03");
});

test("alt prefix", () => {
    assert.equal(encode(ev(0x41, "a", ALT), Qt), ESC + "a");
    assert.equal(encode(ev(0x43, "", CTRL | ALT), Qt), ESC + "\x03");
    assert.equal(encode(ev(Qt.Key_Return, "", ALT), Qt), ESC + "\r");
    assert.equal(encode(ev(Qt.Key_Backspace, "", ALT), Qt), ESC + "\x7f");
    assert.equal(encode(ev(Qt.Key_Tab, "", ALT), Qt), ESC + "\t");
    assert.equal(encode(ev(0x44, "d", ALT | SHIFT), Qt), ESC + "D");
});

test("cyrillic and unicode typing", () => {
    assert.equal(encode(ev(0x441, "с"), Qt), "с");
    assert.equal(encode(ev(0x421, "С", SHIFT), Qt), "С");
    assert.equal(encode(ev(0x436, "ж"), Qt), "ж");
    assert.equal(encode(ev(0x44f, "я"), Qt), "я");
    assert.equal(encode(ev(0x436, "ж", ALT), Qt), ESC + "ж");
    assert.equal(encode(ev(0x1f600, "\u{1f600}"), Qt), "\u{1f600}");
    // text empty: fall back to the unicode key code point
    assert.equal(encode(ev(0x441, ""), Qt), "с");
    assert.equal(encode(ev(0x1f600, ""), Qt), "\u{1f600}");
    // ctrl+cyrillic has no control mapping
    assert.equal(encode(ev(0x441, "с", CTRL), Qt), "");
});

test("printable ascii typing", () => {
    assert.equal(encode(ev(0x61, "a"), Qt), "a");
    assert.equal(encode(ev(0x41, "A", SHIFT), Qt), "A");
    assert.equal(encode(ev(0x20, " "), Qt), " ");
    assert.equal(encode(ev(0x2f, "/"), Qt), "/");
    assert.equal(encode(ev(0x61, ""), Qt), "a");
});

test("unknown keys return empty string", () => {
    assert.equal(encode(ev(Qt.Key_Shift, "", SHIFT), Qt), "");
    assert.equal(encode(ev(0x01ffffff, ""), Qt), "");
    assert.equal(encode(ev(0x41, "", CTRL | 0x10000000), Qt), "\x01");
    assert.equal(encode(ev(0x110000, "", 0), Qt), "");
    assert.equal(encode(ev(0x20, "\x00", CTRL), Qt), "\x00");
    assert.equal(encode(null, Qt), "");
});

test("missing Qt argument falls back to standard constants", () => {
    assert.equal(encode({ key: Qt.Key_Left, text: "", modifiers: CTRL }), ESC + "[1;5D");
    assert.equal(encode({ key: 0x421, text: "С", modifiers: 0 }), "С");
    assert.equal(encode({ key: 0x43, text: "", modifiers: CTRL }), "\x03");
});
