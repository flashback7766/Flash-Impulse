// A single definition drives the editor, defaults and saved-state validation.
// Keep the field names stable. Only explicit choices go into desktopLayouts.
function range(name, title, value, min, max, step, unit) {
    return {name, title, value, min, max, step, unit, type: "range"}
}
function flag(name, title, value = true) {
    return {name, title, value, type: "flag"}
}
function choice(name, title, labels) {
    return {name, title, labels, value: 0, type: "choice"}
}
function custom(name, title, type) {
    return {name, title, type, value: ""}
}

var surface = [
    range("opacity", "Card opacity", 90, 0, 100, 1, "%"),
    range("blur", "Blur strength", 60, 0, 100, 1, "%"),
    range("radius", "Corners", 10, 0, 48, 1, "px"),
    range("padding", "Padding", 100, 0, 175, 5, "%"),
    custom("background", "Fill color", "color"),
    custom("ink", "Text color", "color"),
    custom("accent", "Accent", "color")
]
var spacing = range("spacing", "Spacing", 100, 0, 175, 5, "%")
var family = custom("font", "Font", "font")
var size = range("scale", "Text size", 100, 75, 150, 5, "%")
var weight = range("weight", "Font weight", 550, 300, 850, 50, "")
var alignment = choice("align", "Alignment", ["Auto", "Left", "Center", "Right"])
var arrangement = choice("arrangement", "Arrangement", ["Auto", "Horizontal", "Vertical"])
var header = flag("header", "Show title")
var content = {
    clock: [
        choice("arrangement", "Arrangement", ["Auto", "Stacked digits", "Date below", "Date beside"]),
        choice("timeMode", "Time format", ["System", "24 hours", "12 hours", "Custom"]),
        custom("timePattern", "Custom time", "pattern"),
        flag("seconds", "Seconds", false),
        choice("dateMode", "Date format", ["Full date", "Short date", "Day of week", "Custom", "Hidden"]),
        custom("datePattern", "Custom date", "pattern"),
        choice("week", "Week strip", ["Auto", "Show", "Hide"]),
        flag("highlight", "Accent digits")
    ],
    battery: [
        arrangement, choice("gauge", "Charge gauge", ["Dial", "Charge bar"]),
        flag("icon", "Battery icon"), flag("eta", "Time remaining"),
        flag("watts", "Power draw"), flag("health", "Battery health")
    ],
    calendar: [
        choice("firstDay", "Week starts on", ["System", "Monday", "Sunday", "Saturday"]),
        choice("summary", "Today summary", ["Auto", "Show", "Hide"]),
        flag("weekdays", "Weekday labels"), flag("adjacent", "Other months"),
        flag("weekends", "Accent weekends", false)
    ],
    resources: [
        choice("arrangement", "Arrangement", ["Auto", "Rows", "Columns"]),
        flag("cpu", "CPU"), flag("ram", "RAM"), flag("gpu", "GPU"),
        choice("vram", "VRAM", ["Auto", "Show", "Hide"]),
        flag("charts", "History graphs"), flag("detail", "Temperatures and memory"),
        custom("ramColor", "RAM color", "color"), custom("gpuColor", "GPU color", "color"),
        custom("vramColor", "VRAM color", "color")
    ],
    player: [
        arrangement, flag("cover", "Album art"), flag("artist", "Artist"),
        flag("controls", "Playback controls"), flag("progress", "Seek bar"),
        flag("keepIdle", "Show when idle", false)
    ],
    weather: [
        arrangement, flag("icon", "Weather icon"), flag("city", "Location"),
        flag("condition", "Conditions"), flag("feels", "Feels like"),
        flag("humidity", "Humidity"), flag("wind", "Wind")
    ],
    notes: [header, flag("counter", "Character count"), alignment],
    fastfetch: [
        choice("arrangement", "Arrangement", ["Auto", "Table", "Columns"]),
        range("interval", "Refresh interval", 10, 5, 120, 5, "s"), header,
        flag("os", "OS"), flag("kernel", "Kernel"), flag("uptime", "Uptime"),
        flag("cpu", "CPU"), flag("memory", "Memory"), flag("swap", "Swap")
    ],
    terminal: [
        range("scrollSpeed", "Scroll speed", 100, 25, 300, 5, "%"),
        flag("scrollHint", "Scrollback indicator"),
        flag("images", "Inline images"),
        flag("mouse", "Send mouse input to TUI apps")
    ]
}

function sections(key) {
    if (!key) return [surface.slice(0, 2)]
    const type = key === "terminal" ? [family, range("fontSize", "Font size", 14, 9, 28, 1, "px")]
        : key === "clock" ? [family, size, weight, custom("dateFont", "Date font", "font"),
            range("dateSize", "Date size", 100, 65, 160, 5, "%"), alignment]
        : [family, size, weight]
    return [key === "terminal" || key === "clock" ? surface : surface.concat([spacing]), type, content[key] ?? []]
}

function schemaFor(key) {
    const fields = {}
    for (const section of sections(key))
        for (const field of section) fields[field.name] = field
    return fields
}
var schema = {}
var defaults = {}
for (const key of Object.keys(content)) {
    schema[key] = schemaFor(key)
    defaults[key] = {}
    for (const name of Object.keys(schema[key])) defaults[key][name] = schema[key][name].value
}

function resolve(key, style) {
    return style ? Object.assign({}, defaults[key], style) : defaults[key]
}

function valid(field, value) {
    if (!field) return undefined
    switch (field.type) {
    case "range":
        if (!Number.isFinite(value)) return undefined
        return Math.min(field.max, Math.max(field.min, Math.round(value / field.step) * field.step))
    case "choice":
        return Number.isInteger(value) && value >= 0 && value < field.labels.length ? value : undefined
    case "flag":
        return typeof value === "boolean" ? value : undefined
    case "color":
        return typeof value === "string" && /^#[\da-f]{6}$/i.test(value) ? value : undefined
    case "font":
    case "pattern":
        return typeof value === "string" && value.trim().length && value.length <= (field.type === "font" ? 120 : 60)
            && !/[\x00-\x1f]/.test(value) ? value.trim() : undefined
    }
    return undefined
}

// A missing field inherits the monitor value. Keep the style independent of
// placement so moving, resizing and toggling a widget never erases it.
function restoreStyles(styles, catalog) {
    const result = {}
    for (const key of Object.keys(catalog)) {
        const overrides = styles?.[key]
        if (!overrides || typeof overrides !== "object") continue
        const style = {}
        for (const field of Object.keys(schema[key] ?? {})) {
            const value = valid(schema[key][field], overrides[field])
            if (value !== undefined) style[field] = value
        }
        if (style.opacity !== undefined) style.opacity = Math.max(catalog[key].minOpacity ?? 0, style.opacity)
        if (Object.keys(style).length) result[key] = style
    }
    return result
}

function setStyle(styles, key, field, value) {
    const spec = schema[key]?.[field]
    if (!spec) return styles
    const clean = value === null ? null : valid(spec, value)
    if (clean === undefined) return styles
    const next = Object.assign({}, styles)
    const style = Object.assign({}, styles[key])
    if (clean === null) delete style[field]
    else style[field] = clean
    if (Object.keys(style).length) next[key] = style
    else delete next[key]
    return next
}
