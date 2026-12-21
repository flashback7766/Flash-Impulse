function valid(r) {
    return !!r && [r.x,r.y,r.w,r.h].every(Number.isFinite) && r.w > 0 && r.h > 0
}

function intersects(a, b) {
    return valid(a) && valid(b) && a.x < b.x + b.w && b.x < a.x + a.w
        && a.y < b.y + b.h && b.y < a.y + a.h
}

function bounds(m) {
    if (!m) return null
    const scale = m.scale ?? 1
    if (!Number.isFinite(scale) || scale <= 0) return null
    const swap = m.transform % 2
    return {x:m.x, y:m.y, w:(swap ? m.height : m.width) / scale,
        h:(swap ? m.width : m.height) / scale}
}

function clientRect(win) {
    return {x:win.at?.[0], y:win.at?.[1], w:win.size?.[0], h:win.size?.[1]}
}

function same(a, b) {
    if (!a || !b) return false
    return (!!a.name && a.name === b.name) || (!!a.address && a.address !== "0x0" && a.address === b.address)
        || (!!a.id && a.id === b.id)
}

function isSpecial(ws) {
    return !!ws && (ws.id < 0 || (typeof ws.name === "string" && ws.name.startsWith("special:")))
}

function onScreen(win, monitors) {
    if (!win || win.hidden || win.mapped === false || win.opacity === 0) return false
    const special = isSpecial(win.workspace)
    return monitors.some(m => intersects(clientRect(win), bounds(m))) &&
        ((win.pinned && !special) || !win.workspace || monitors.some(m =>
            same(win.workspace, m.activeWorkspace) || same(win.workspace, m.specialWorkspace)))
}

function unobstructed(box, output, monitors, windows, layers) {
    const monitor = monitors.find(m => m.name === output)
    if (!monitor || !valid(box)) return false
    const screen = bounds(monitor)
    if (!valid(screen) || box.x < 0 || box.y < 0 || box.x + box.w > screen.w + 1
            || box.y + box.h > screen.h + 1) return false
    const area = {x:box.x + screen.x, y:box.y + screen.y, w:box.w, h:box.h}
    if (windows.some(w => w && intersects(area, clientRect(w)) && onScreen(w, monitors))) return false
    const levels = layers?.[output]?.levels ?? {}
    for (const level of [1,2,3]) {
        for (const layer of levels[level] ?? []) {
            if (!layer || layer.opacity === 0 || layer.mapped === false || layer.hidden) continue
            if (["quickshell:background","quickshell:bar","quickshell:overlay","quickshell:popup","waybar"].includes(layer.namespace)) continue
            if (intersects(area, layer)) return false
        }
    }
    return true
}
