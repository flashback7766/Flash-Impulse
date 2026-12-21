// Pure JS library for QML: import "keys.js" as Keys
// Keys.encode(event, Qt) returns the raw terminal bytes (as a unicode string)
// for a QtQuick Keys.onPressed event, or "" if the key is unhandled.
// Cursor/function keys use normal (non-application) xterm sequences.

var KEY_FALLBACK = {
    Escape: 0x01000000,
    Tab: 0x01000001,
    Backtab: 0x01000002,
    Backspace: 0x01000003,
    Return: 0x01000004,
    Enter: 0x01000005,
    Insert: 0x01000006,
    Delete: 0x01000007,
    Home: 0x01000010,
    End: 0x01000011,
    Left: 0x01000012,
    Up: 0x01000013,
    Right: 0x01000014,
    Down: 0x01000015,
    PageUp: 0x01000016,
    PageDown: 0x01000017,
    F1: 0x01000030,
    F2: 0x01000031,
    F3: 0x01000032,
    F4: 0x01000033,
    F5: 0x01000034,
    F6: 0x01000035,
    F7: 0x01000036,
    F8: 0x01000037,
    F9: 0x01000038,
    F10: 0x01000039,
    F11: 0x0100003a,
    F12: 0x0100003b
};

var CURSOR_FINAL = {
    Up: "A",
    Down: "B",
    Right: "C",
    Left: "D",
    Home: "H",
    End: "F"
};

var TILDE_CODE = {
    Insert: 2,
    Delete: 3,
    PageUp: 5,
    PageDown: 6,
    F5: 15,
    F6: 17,
    F7: 18,
    F8: 19,
    F9: 20,
    F10: 21,
    F11: 23,
    F12: 24
};

var SS3_FINAL = {
    F1: "P",
    F2: "Q",
    F3: "R",
    F4: "S"
};

function _keyValue(Qt, name) {
    if (Qt) {
        var v = Qt["Key_" + name];
        if (typeof v === "number")
            return v;
    }
    return KEY_FALLBACK[name];
}

function _modValue(Qt, name, fallback) {
    if (Qt) {
        var v = Qt[name];
        if (typeof v === "number")
            return v;
    }
    return fallback;
}

function _keyName(Qt, key) {
    for (var name in KEY_FALLBACK) {
        if (_keyValue(Qt, name) === key)
            return name;
    }
    return "";
}

function _fromCodePoint(cp) {
    if (cp <= 0xffff)
        return String.fromCharCode(cp);
    cp -= 0x10000;
    return String.fromCharCode(0xd800 + (cp >> 10), 0xdc00 + (cp & 0x3ff));
}

function _isPrintable(text) {
    for (var i = 0; i < text.length; i++) {
        var c = text.charCodeAt(i);
        if (c < 0x20 || c === 0x7f)
            return false;
    }
    return text.length > 0;
}

function encode(event, Qt) {
    if (!event)
        return "";

    var key = event.key;
    if (typeof key !== "number")
        key = 0;

    var mods = event.modifiers;
    if (typeof mods !== "number")
        mods = 0;

    var shift = (mods & _modValue(Qt, "ShiftModifier", 0x02000000)) !== 0;
    var ctrl = (mods & _modValue(Qt, "ControlModifier", 0x04000000)) !== 0;
    var alt = (mods & _modValue(Qt, "AltModifier", 0x08000000)) !== 0;

    var text = typeof event.text === "string" ? event.text : "";
    var name = _keyName(Qt, key);
    var prefix = alt ? "\x1b" : "";
    var m = 1 + (shift ? 1 : 0) + (alt ? 2 : 0) + (ctrl ? 4 : 0);
    var seq;

    if (name === "Backtab" || (name === "Tab" && shift))
        return "\x1b[Z";

    seq = CURSOR_FINAL[name];
    if (seq) {
        if (m === 1)
            return "\x1b[" + seq;
        return "\x1b[1;" + m + seq;
    }

    if (TILDE_CODE[name] !== undefined) {
        if (m === 1)
            return "\x1b[" + TILDE_CODE[name] + "~";
        return "\x1b[" + TILDE_CODE[name] + ";" + m + "~";
    }

    seq = SS3_FINAL[name];
    if (seq) {
        if (m === 1)
            return "\x1bO" + seq;
        return "\x1b[1;" + m + seq;
    }

    if (name === "Tab")
        return prefix + "\t";

    if (name === "Return" || name === "Enter")
        return prefix + "\r";

    if (name === "Backspace")
        return prefix + "\x7f";

    if (name === "Escape")
        return "\x1b";

    if (ctrl) {
        var code = -1;
        if (key >= 0x41 && key <= 0x5a)
            code = key - 0x40;
        else if (key >= 0x61 && key <= 0x7a)
            code = key - 0x60;
        else if (key === 0x20 || key === 0x40)
            code = 0;
        else if (key === 0x5b)
            code = 0x1b;
        else if (key === 0x5c)
            code = 0x1c;
        else if (key === 0x5d)
            code = 0x1d;
        else if (key === 0x5e)
            code = 0x1e;
        else if (key === 0x5f)
            code = 0x1f;
        else if (key === 0x3f)
            code = 0x7f;

        if (code >= 0)
            return prefix + String.fromCharCode(code);
        return "";
    }

    if (_isPrintable(text)) {
        if (shift && text.length === 1 && key >= 0x41 && key <= 0x5a) {
            var lower = text.charCodeAt(0);
            if (lower >= 0x61 && lower <= 0x7a)
                text = String.fromCharCode(lower - 0x20);
        }
        return prefix + text;
    }

    if (text === "") {
        if (key >= 0x20 && key <= 0x7e)
            return prefix + String.fromCharCode(key);
        if (key >= 0xa0 && key < 0x01000000 && key <= 0x10ffff &&
                !(key >= 0xd800 && key <= 0xdfff))
            return prefix + _fromCodePoint(key);
    }

    return "";
}
