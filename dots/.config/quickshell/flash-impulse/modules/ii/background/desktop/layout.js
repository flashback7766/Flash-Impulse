// Store position as a fraction of the remaining travel. A widget pinned to
// the right edge stays there when the screen, scale or bar orientation changes.
function clamp(n, lo, hi) {
    return Math.max(lo, Math.min(hi, n))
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
