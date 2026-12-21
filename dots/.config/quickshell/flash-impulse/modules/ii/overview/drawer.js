// A slot is a desktop ID or { name, apps: [id, ...] }. No desktop entries,
// paths or launch commands are serialized. Missing apps keep their places.
function idOf(id) {
    return String(id || "").replace(/\.desktop$/, "")
}

function fold(value) {
    return String(value || "").toLowerCase().replace(/[\u00c0-\u024f]/g, c => c.normalize("NFD")[0])
}

function catalog(entries, pins) {
    const ranks = new Map()
    for (const pin of pins) if (!ranks.has(idOf(pin))) ranks.set(idOf(pin), ranks.size)
    const apps = []
    for (const entry of entries) {
        if (!entry || entry.noDisplay || !entry.name || !entry.id) continue
        const id = idOf(entry.id)
        const name = fold(entry.name)
        apps.push({
            id, entry, name: entry.name, title: name, key: fold(id),
            words: name.split(/[\s_.-]+/),
            tags: [entry.genericName, ...entry.keywords].filter(Boolean).map(fold),
            rank: ranks.has(id) ? ranks.get(id) : ranks.size
        })
    }
    return apps.sort((a, b) => a.rank - b.rank || a.name.localeCompare(b.name) || a.id.localeCompare(b.id))
}

function alternateLayout(text) {
    const ru = "йцукенгшщзхъфывапролджэячсмитьбю"
    const en = "qwertyuiop[]asdfghjkl;'zxcvbnm,."
    return text.replace(/[а-я]/g, ch => en[ru.indexOf(ch)] || ch)
}

function score(app, q) {
    if (app.title === q) return 100
    if (app.key === q) return 95
    if (app.title.startsWith(q)) return 90
    if (app.words.some(w => w.startsWith(q))) return 80
    if (app.title.includes(q)) return 75
    if (app.tags.includes(q)) return 70
    if (app.tags.some(t => t.startsWith(q))) return 60
    if (app.key.includes(q)) return 55
    if (app.tags.some(t => t.includes(q))) return 40
    // Short, ordered abbreviations such as "vsc". Never match across fields.
    if (q.length < 3 || q.length > app.title.length) return 0
    let pos = -1
    for (const letter of q) {
        pos = app.title.indexOf(letter, pos + 1)
        if (pos < 0) return 0
    }
    return 20
}

function search(apps, text) {
    const query = fold(text).trim()
    if (!query) return apps
    const alt = alternateLayout(query)
    const ranked = []
    for (const app of apps) {
        let weight = score(app, query)
        if (alt !== query) weight = Math.max(weight, score(app, alt) - 2)
        if (weight > 0) ranked.push({app, weight})
    }
    return ranked.sort((a, b) => b.weight - a.weight).map(r => r.app)
}

// Keep suites with many near-identical utilities together on first use.
// A manual order (including ungrouping) always takes precedence.
function initialLayout(apps) {
    const families = new Map()
    const order = []
    for (const app of apps) {
        const prefix = app.name.match(/^([A-Z][a-zA-Z]{3,})\s/)?.[1]
            || app.name.match(/^([A-Z][a-z]{3,})[A-Z][a-z]/)?.[1]
        if (!prefix) {
            order.push(app.id)
            continue
        }
        if (!families.has(prefix)) {
            const family = {name: prefix, apps: []}
            families.set(prefix, family)
            order.push(family)
        }
        families.get(prefix).apps.push(app.id)
    }
    const slots = []
    for (const entry of order) {
        if (entry.apps && entry.apps.length < 3) slots.push(...entry.apps)
        else slots.push(entry)
    }
    return slots
}

function arrange(apps, pins, layout) {
    const byId = new Map(apps.map(a => [a.id, a]))
    const seen = new Set()
    const tiles = []
    const slots = []
    function take(id) {
        if (!id || seen.has(id)) return false
        seen.add(id)
        return true
    }
    function add(id, pinned) {
        if (!take(id)) return
        if (!pinned) slots.push(id)
        if (byId.has(id)) tiles.push(Object.assign({}, byId.get(id), {slot: id, pinned}))
    }
    for (const pin of pins) add(idOf(pin), true)
    const ordered = layout.length ? layout : initialLayout(apps.filter(a => !seen.has(a.id)))
    for (const item of ordered) {
        if (typeof item === "string") {
            add(idOf(item), false)
        } else if (item?.apps && typeof item.apps === "object" && Number.isInteger(item.apps.length)) {
            // JsonAdapter exposes a sequence rather than a native JS Array.
            const ids = Array.from(item.apps, idOf).filter(take)
            if (ids.length < 2) {
                if (ids.length) {
                    slots.push(ids[0])
                    if (byId.has(ids[0])) tiles.push(Object.assign({}, byId.get(ids[0]), {slot: ids[0]}))
                }
                continue
            }
            const slot = { name: String(item.name || ""), apps: ids }
            const members = ids.map(id => byId.get(id)).filter(Boolean)
            slots.push(slot)
            if (members.length) tiles.push({ name: slot.name, members, slot })
        }
    }
    for (const app of apps) add(app.id, false)
    return {tiles, slots}
}

// Return a new layout only on a valid drop. Pins are a separate, shared
// preference (the old command palette uses them too).
function move(board, pins, from, to, mode, folderName) {
    const source = board.tiles[from]
    const target = board.tiles[to]
    if (!source || source === target || (mode === "group" && (!target || source.members))) return null
    const layout = board.slots.filter(s => s !== source.slot)
    const nextPins = Array.from(pins, idOf).filter(id => id !== source.slot)
    if (mode === "group") {
        const folder = target.members
            ? { name: target.name, apps: target.slot.apps.concat(source.id) }
            : { name: folderName, apps: [target.id, source.id] }
        if (target.pinned) {
            nextPins.splice(nextPins.indexOf(target.id), 1)
            layout.unshift(folder)
        } else {
            layout[layout.indexOf(target.slot)] = folder
        }
    } else if (target?.pinned && !source.members) {
        nextPins.splice(nextPins.indexOf(target.id) + Number(mode === "after"), 0, source.id)
    } else {
        const at = !target ? layout.length : target.pinned ? 0 : layout.indexOf(target.slot) + Number(mode === "after")
        layout.splice(at, 0, source.slot)
    }
    return { layout, pins: nextPins }
}

function editFolder(board, folder, action, value) {
    const layout = board.slots.slice()
    const index = layout.indexOf(folder.slot)
    if (index < 0) return layout
    const ids = folder.slot.apps
    if (action === "rename" && value.trim()) layout[index] = {name: value.trim(), apps: ids}
    if (action === "dissolve") layout.splice(index, 1, ...ids)
    if (action === "extract" && ids.includes(value)) {
        const remaining = ids.filter(id => id !== value)
        layout.splice(index, 1, remaining.length > 1 ? {name: folder.name, apps: remaining} : remaining[0], value)
    }
    return layout
}
