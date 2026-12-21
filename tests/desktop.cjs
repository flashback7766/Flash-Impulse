const assert = require("node:assert/strict")
const fs = require("node:fs")
const vm = require("node:vm")
const layout = {}
vm.runInNewContext(fs.readFileSync("dots/.config/quickshell/flash-impulse/modules/ii/background/desktop/layout.js", "utf8"), layout)
const spec = {x:1, y:1, w:310, h:160, minW:240, minH:110}
const catalog = {clock:spec, player:spec}
const a = layout.insert({}, "clock", catalog, 1366, 714)
const b = layout.insert(a, "player", catalog, 1366, 714)
assert.equal(a.player, undefined)
assert.equal(b.clock, a.clock)
const saved = layout.restore(JSON.parse(JSON.stringify(b)), catalog)
const first = layout.geometry(saved.clock, spec, 1366, 714)
const next = layout.geometry(saved.player, spec, 1366, 714)
assert.ok(next.x + next.w <= first.x || next.y + next.h <= first.y)
for (const [width, height] of [[3840,2160], [120,90], [720,1280], [0,0]]) {
    const box = layout.geometry(saved.clock, spec, width, height)
    assert.equal(box.x + box.w, width)
    assert.equal(box.y + box.h, height)
    assert.ok(box.x >= 0 && box.y >= 0)
}
const moved = layout.store(123, 345, 370, 190, 1200, 800)
assert.deepEqual({...layout.geometry(moved, spec, 1200, 800)}, {x:123, y:345, w:370, h:190})
const clean = layout.restore({clock:{x:-3,y:9,w:12,h:-8}, player:{x:NaN}, unknown:spec},catalog)
assert.deepEqual(Object.keys(clean), ["clock"])
assert.deepEqual({...clean.clock}, {x:0,y:1,w:240,h:110})

// Keep compositor geometry in sync with the shell without a runtime dependency.
const tokens = fs.readFileSync("dots/.config/quickshell/flash-impulse/modules/common/Impulse.qml", "utf8")
const general = fs.readFileSync("dots/.config/hypr/hyprland/general.lua", "utf8")
const rules = fs.readFileSync("dots/.config/hypr/hyprland/rules.lua", "utf8")
const metric = name => Number(tokens.match(new RegExp("int " + name + ": ([0-9]+)"))[1])
const setting = name => Number(general.match(new RegExp("\\b" + name + " = ([0-9.]+)"))[1])
assert.equal(setting("rounding"), metric("panelRadius"))
assert.equal(setting("rounding_power"), 2)
assert.equal(setting("gaps_in") * 2, metric("groupGap"))
assert.equal(setting("window_gap"), metric("groupGap"))
assert.equal(setting("gaps_out"), metric("panelInset"))
assert.equal(setting("monitor_gap"), metric("panelInset"))
assert.doesNotMatch(rules, /dropdown-terminal.*rounding\s*=/)

// Style helpers: per-monitor settings separate from geometry.
vm.runInNewContext(fs.readFileSync("dots/.config/quickshell/flash-impulse/modules/ii/background/desktop/styles.js", "utf8"), layout)
const styleCatalog = {
    clock: {minW: 240, minH: 110},
    terminal: {minW: 300, minH: 180, minOpacity: 35}
}
assert.equal(layout.percent(0, 50), 0)
assert.equal(layout.percent(35.6, 50), 36)
assert.equal(layout.percent(-7, 50), 0)
assert.equal(layout.percent(140, 50), 100)
assert.equal(layout.percent(NaN, 50), 50)
assert.equal(layout.percent(Infinity, 50), 50)
assert.equal(layout.percent("50", 50), 50)
assert.equal(layout.percent(undefined, 50), 50)

const rawStyles = {
    clock: {opacity: 42.6, blur: 120},
    terminal: {opacity: 10, blur: -3},
    unknown: {opacity: 50, blur: 10}
}
const plain = value => JSON.parse(JSON.stringify(value))
const cleanStyles = layout.restoreStyles(rawStyles, styleCatalog)
assert.deepEqual(plain(cleanStyles), {
    clock: {opacity: 43, blur: 100},
    terminal: {opacity: 35, blur: 0}
})
assert.notEqual(cleanStyles, rawStyles)
assert.notEqual(cleanStyles.clock, rawStyles.clock)
assert.deepEqual(plain(layout.restoreStyles({
    clock: {opacity: NaN, blur: "bad"},
    terminal: {},
    unknown: {opacity: 1}
}, styleCatalog)), {})
assert.deepEqual(plain(layout.restoreStyles(null, styleCatalog)), {})
assert.deepEqual(plain(layout.restoreStyles({clock: {opacity: 0, blur: 0}}, styleCatalog)), {
    clock: {opacity: 0, blur: 0}
})
assert.deepEqual(plain(layout.restoreStyles(cleanStyles, styleCatalog)), plain(cleanStyles))

const baseStyles = {clock: {opacity: 40, blur: 15}, terminal: {blur: 8}}
const withZero = layout.setStyle(baseStyles, "clock", "opacity", 0)
assert.deepEqual(plain(withZero.clock), {opacity: 0, blur: 15})
assert.deepEqual(plain(withZero.terminal), {blur: 8})
assert.deepEqual({...baseStyles.clock}, {opacity: 40, blur: 15})
assert.notEqual(withZero, baseStyles)
assert.notEqual(withZero.clock, baseStyles.clock)

const resetOne = layout.setStyle(withZero, "clock", "opacity", null)
assert.deepEqual(plain(resetOne.clock), {blur: 15})
assert.deepEqual(plain(resetOne.terminal), {blur: 8})
assert.deepEqual(plain(withZero.clock), {opacity: 0, blur: 15})
const resetAll = layout.setStyle(resetOne, "clock", "blur", null)
assert.deepEqual(plain(resetAll), {terminal: {blur: 8}})
const resetTerminal = layout.setStyle(resetAll, "terminal", "blur", null)
assert.deepEqual(plain(resetTerminal), {})

const ignoredField = layout.setStyle(baseStyles, "clock", "volume", 5)
assert.deepEqual(plain(ignoredField), plain(baseStyles))
const ignoredValue = layout.setStyle(baseStyles, "clock", "blur", NaN)
assert.deepEqual(plain(ignoredValue), plain(baseStyles))
const terminalMin = layout.restoreStyles(
    layout.setStyle({}, "terminal", "opacity", 10), styleCatalog)
assert.deepEqual(plain(terminalMin), {terminal: {opacity: 35}})
assert.equal(layout.setStyle({}, "clock", "blur", 48.7).clock.blur, 49)

// Every option in the editor must round-trip independently of the geometry.
for (const key of Object.keys(layout.content)) {
    const fields = layout.sections(key).flat()
    assert.equal(new Set(fields.map(f => f.name)).size, fields.length, key)
    assert.deepEqual(plain(layout.resolve(key)), plain(layout.defaults[key]))
    for (const field of fields) {
        const value = {flag: false, range: field.max, font: "Roboto", pattern: "dd MMMM",
            color: "#aa7F2F", choice: 1}[field.type]
        const draft = layout.setStyle({}, key, field.name, value)
        const restored = layout.restoreStyles(plain(draft), {[key]: spec})
        assert.deepEqual(plain(restored), {[key]: {[field.name]: value}})
        assert.equal(layout.resolve(key, restored[key])[field.name], value)
        assert.deepEqual(plain(layout.setStyle(draft, key, field.name, null)), {})
    }
}
assert.deepEqual(plain(layout.restoreStyles({
    clock: {font: " Roboto ", dateFont: "a\nb", accent: "#abc", seconds: "false",
        timeMode: 20, dateMode: -1, datePattern: "x".repeat(61), weight: 679, header: true},
    terminal: {fontSize: -8, images: false, scrollSpeed: 1150, weight: 500}
}, styleCatalog)), {
    clock: {font: "Roboto", weight: 700},
    terminal: {fontSize: 9, images: false, scrollSpeed: 300}
})
