// Store position as a fraction of the remaining travel. A widget pinned to
// the right edge stays there when the screen, scale or bar orientation changes.
function clamp(n, lo, hi) {
    return Math.max(lo, Math.min(hi, n))
}

function clockSpec(title) {
    return {title, icon: "schedule", file: "DeskClock", minW: 240, minH: 112, w: 330, h: 154, x: 0.025, y: 0.035}
}

// Qt format strings may contain both quoted letters and doubled apostrophes.
function minutePattern(pattern) {
    const result = pattern.replace(/''|'(?:''|[^'])*'?|[:.,]?[sz]+/g,
        part => part[0] === "'" ? part : "").trim()
    return /[hHm]/.test(result.replace(/''|'(?:''|[^'])*'?/g, "")) ? result : "hh:mm"
}

function hasSeconds(pattern) {
    return /[sz]/.test(pattern.replace(/''|'(?:''|[^'])*'?/g, ""))
}

function clockSplit(settings, width, height) {
    return (settings.arrangement === 3 || !settings.arrangement && width >= height * 3)
        && settings.dateMode !== 4 && width >= 300
}

function clockWeek(settings, width, height) {
    return !clockSplit(settings, width, height) && settings.week !== 2 && height >= (settings.week === 1 ? 186 : 244)
        && (settings.week === 1 || width < height * 1.55)
}

// Place the clock and charge row as a single composition above the horizon.
// The returned box is centered in the *display*, independent of the desktop bar.
function ambientClock(w, h, battery, stacked) {
    const reserve = battery ? 30 : 0
    const height = Math.min(stacked ? 280 : 196, Math.max(1, h * 0.37 - reserve))
    const width = Math.min(w * 0.88, stacked ? 280 : 440)
    return {x: (w - width) / 2, y: Math.max(8, h * 0.285 - (height + reserve) / 2),
        w: width, h: height}
}

// The vertical bend is a quadratic with a control point above the straight
// path. Keep the top of the interpolated clock on-screen, even at the edge.
function clockLift(dx, dy, screenHeight, startTop, endTop) {
    return Math.min(Math.abs(dx) * 0.38 + Math.max(0, dy), screenHeight * 0.22,
        Math.max(0, startTop + endTop))
}

function geometry(item, spec, width, height) {
    const w = Math.min(width, Math.max(spec.minW, item.w))
    const h = Math.min(height, Math.max(spec.minH, item.h))
    return { x: Math.round(item.x * (width - w)), y: Math.round(item.y * (height - h)), w, h }
}

function store(x, y, w, h, width, height) {
    return {
        x: clamp(x / Math.max(1, width - w), 0, 1),
        y: clamp(y / Math.max(1, height - h), 0, 1),
        w: Math.round(w), h: Math.round(h)
    }
}

// A shared profile has a reference canvas. Keep relative edge anchors and
// scale each axis in logical pixels, independently of monitor DPI or rotation.
// Standalone and legacy profiles retain their exact pixel sizes.
function project(profile, catalog, width, height) {
    const items = restore(profile?.items, catalog)
    if (!(profile?.areaWidth > 0 && profile.areaHeight > 0 && width > 0 && height > 0)) return items
    for (const key of Object.keys(items)) {
        const item = items[key], spec = catalog[key]
        item.w = Math.max(spec.minW, Math.min(width, Math.round(item.w * width / profile.areaWidth)))
        item.h = Math.max(spec.minH, Math.min(height, Math.round(item.h * height / profile.areaHeight)))
    }
    return items
}

// Remap only the widgets actually edited on another display. Rounding a
// 1200p layout to 1080p and back on every save would cause slow drift.
function sharedProfile(draft, prior, catalog) {
    if (!prior?.enabled || !prior.areaWidth || !prior.areaHeight)
        return Object.assign({}, draft, {output: "*", source: draft.output, enabled: true})
    const projected = project(prior, catalog, draft.areaWidth, draft.areaHeight)
    const items = project(draft, catalog, prior.areaWidth, prior.areaHeight)
    for (const key of Object.keys(items)) {
        for (const field of ["w", "h"])
            if (projected[key]?.[field] === draft.items[key][field]) items[key][field] = prior.items[key][field]
    }
    return Object.assign({}, draft, {output: "*", enabled: true, source: prior.source,
        areaWidth: prior.areaWidth, areaHeight: prior.areaHeight, items})
}

function restore(items, catalog) {
    const result = {}
    for (const key of Object.keys(catalog)) {
        const item = items?.[key]
        if (item && [item.x, item.y, item.w, item.h].every(Number.isFinite))
            result[key] = { x: clamp(item.x, 0, 1), y: clamp(item.y, 0, 1),
                w: Math.max(catalog[key].minW, item.w), h: Math.max(catalog[key].minH, item.h) }
    }
    return result
}

// Try the preferred corner first, then adjacent edges. Never move a user's
// existing widgets when adding one to a crowded monitor.
function insert(items, key, catalog, width, height) {
    const spec = catalog[key]
    const initial = geometry(spec, spec, width, height)
    const taken = Object.keys(items).map(k => geometry(items[k], catalog[k], width, height))
    const xs = [initial.x, 0, width - initial.w]
    const ys = [initial.y, 0, height - initial.h]
    for (const box of taken) {
        xs.push(box.x + box.w + 16, box.x - initial.w - 16)
        ys.push(box.y + box.h + 16, box.y - initial.h - 16)
    }
    let best = initial, score = Infinity
    for (const x of xs) for (const y of ys) {
        if (x < 0 || y < 0 || x + initial.w > width || y + initial.h > height) continue
        let cost = 0
        for (const box of taken) {
            const dx = Math.min(x + initial.w, box.x + box.w) - Math.max(x, box.x)
            const dy = Math.min(y + initial.h, box.y + box.h) - Math.max(y, box.y)
            cost += Math.max(0, dx + 8) * Math.max(0, dy + 8)
        }
        if (cost < score) {
            best = { x, y, w: initial.w, h: initial.h }
            score = cost
        }
    }
    return Object.assign({}, items, { [key]: store(best.x, best.y, best.w, best.h, width, height) })
}

function percent(value, fallback) {
    return Number.isFinite(value) ? Math.round(clamp(value, 0, 100)) : fallback
}
