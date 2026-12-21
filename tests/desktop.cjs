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

// The lock surface uses the same normalized geometry as the editor. The AOD
// target lives in display coordinates, regardless of the bar's orientation.
const clockSpec = layout.clockSpec("Clock")
const savedClock = {x: 0.5, y: 0, w: 336, h: 160}
const placed = layout.restore({clock: savedClock}, {clock: clockSpec}).clock
assert.deepEqual(plain(layout.geometry(placed, clockSpec, 1888, 1110)), {x: 776, y: 0, w: 336, h: 160})
for (const [width, height] of [[1920, 1200], [3840, 2160], [720, 1280], [480, 360], [3440, 1440]]) {
    for (const battery of [true, false]) for (const stacked of [true, false]) {
        const rest = layout.ambientClock(width, height, battery, stacked)
        assert.equal(rest.x + rest.w / 2, width / 2)
        assert.ok(rest.x >= 6 && rest.y >= 6)
        assert.ok(rest.y + rest.h + (battery ? 30 : 0) + 6 <= height / 2 + 1)
        // Include centered, side and edge-pinned clocks at both AOD drift limits.
        for (const x of [0, 0.5, 1]) for (const y of [0, 0.05, 1]) for (const drift of [-6, 6]) {
            const box = layout.geometry({...placed, x, y}, clockSpec, width, height)
            const dx = rest.x + drift + rest.w / 2 - box.x - box.w / 2
            const dy = rest.y + drift + rest.h / 2 - box.y - box.h / 2
            const lift = layout.clockLift(dx, dy, height, box.y, rest.y + drift)
            assert.ok(lift >= 0 && lift <= 0.22 * height)
            if (Math.abs(dx) > 100) assert.ok(lift > 0)
            for (let i = 0; i <= 50; i++) {
                const t = i / 50
                const top = (1 - t) * box.y + t * (rest.y + drift) - lift * t * (1 - t)
                assert.ok(top >= 0 && top + (1 - t) * box.h + t * rest.h <= height + 1e-6)
            }
        }
    }
}
for (const [source, minute] of [
    ["hh:mm:ss.zzz", "hh:mm"], ["h:mm:ss.z AP", "h:mm AP"], ["HH.mm.ss", "HH.mm"],
    ["hh:mm:ss 'o''clock' 'ss.zzz'", "hh:mm 'o''clock' 'ss.zzz'"],
    ["hh:mm''ss.zzz", "hh:mm''"], ["ss", "hh:mm"], ["'s' HH:mm", "'s' HH:mm"]
]) {
    assert.equal(layout.minutePattern(source), minute)
    assert.equal(layout.hasSeconds(minute), false)
}
assert.equal(layout.hasSeconds("HH:mm:ss 's'"), true)

// Share a real 16:10 layout with a 16:9 output. A style edit, a resize of
// another widget or even a very small screen must not shrink the source.
const laptop = {
    output: "eDP-1", areaWidth: 1888, areaHeight: 1110, snap: false, blur: 0, backdrop: 0,
    styles: {clock: {font: "DejaVu Sans"}, terminal: {opacity: 35}},
    items: {clock: savedClock, terminal: {x: 1, y: 1, w: 1168, h: 704}}
}
const original = plain(laptop)
let shared = layout.sharedProfile(laptop, null, styleCatalog)
assert.equal(shared.output, "*")
assert.equal(shared.source, "eDP-1")
assert.equal(shared.enabled, true)
assert.deepEqual(plain(layout.project(null, styleCatalog, 100, 100)), {})
assert.deepEqual(plain(layout.project({items: laptop.items}, styleCatalog, 1888, 990)), laptop.items)
const onOutput = (profile, w, h) => ({
    ...profile, output: "HDMI-A-1", areaWidth: w, areaHeight: h,
    items: layout.project(profile, styleCatalog, w, h)
})
const hdmi = onOutput(shared, 1888, 990)
assert.deepEqual(plain(hdmi.items.clock), {...savedClock, h: 143})
assert.deepEqual(plain(hdmi.items.terminal), {x: 1, y: 1, w: 1168, h: 628})
for (let count = 0; count < 12; count++) {
    for (const [w, h] of [[1888, 990], [128, 80], [640, 1180], [3810, 2022]]) {
        const draft = onOutput(shared, w, h)
        const box = layout.geometry(draft.items.terminal, styleCatalog.terminal, w, h)
        assert.equal(box.x + box.w, w)
        assert.equal(box.y + box.h, h)
        shared = layout.sharedProfile(draft, shared, styleCatalog)
        assert.deepEqual(plain(shared.items), original.items)
    }
}
hdmi.items.clock.x = 0.1
hdmi.items.terminal.h = 540
const edited = layout.sharedProfile(hdmi, shared, styleCatalog)
assert.equal(edited.items.clock.x, 0.1)
assert.equal(edited.items.clock.h, 160)
assert.equal(edited.items.terminal.h, 605)
assert.equal(edited.source, "eDP-1")
assert.deepEqual(plain(edited.styles), original.styles)
assert.equal(edited.backdrop, 0)
assert.deepEqual(laptop, original)
const empty = layout.sharedProfile({...hdmi, items: {}}, shared, styleCatalog)
assert.deepEqual(plain(empty.items), {})
