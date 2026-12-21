pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.modules.common
import "../modules/ii/background/desktop/layout.js" as Layout

// One extra record in desktopLayouts, keyed by "*" (never a DRM connector).
// Original profiles survive sync, disconnects, renames and a shell restart.
Singleton {
    id: root
    readonly property var records: Persistent.states.desktopLayouts
    readonly property var shared: personal("*")
    readonly property bool synced: shared?.enabled === true
    property var boards: ({})

    function attach(board) {
        if (board.output) boards = Object.assign({}, boards, {[board.output]: board})
    }
    function detach(board) {
        const next = Object.assign({}, boards)
        for (const name of Object.keys(next))
            if (next[name] === board) delete next[name]
        boards = next
    }
    function personal(name) {
        return records.find(p => p?.output === name)
    }
    function current(name) {
        return synced ? shared : personal(name)
    }
    function save(record) {
        Persistent.states.desktopLayouts = records.filter(p => p?.output !== record.output).concat([record])
    }
    function source(name) {
        if (name === "*") return shared
        const board = boards[name]
        const stored = personal(name)
        if (!board?.usableWidth || !board.usableHeight) return stored
        return Object.assign({}, stored ?? {items: board.preset(1)}, {output: name,
            areaWidth: board.usableWidth, areaHeight: board.usableHeight})
    }
    function commit(draft, sync, catalog) {
        if (sync) {
            save(Layout.sharedProfile(draft, shared, catalog))
            return
        }
        const own = Object.assign({}, draft)
        // Preserve the original per-output behavior on resolution changes.
        delete own.areaWidth
        delete own.areaHeight
        const others = records.filter(p => p?.output !== own.output)
            .map(p => p?.output === "*" && p.enabled ? Object.assign({}, p, {enabled:false}) : p)
        Persistent.states.desktopLayouts = others.concat([own])
    }
    function synchronize(name) {
        const board = boards[name]
        if (!Persistent.ready || !board?.usableWidth || !board.usableHeight || synced) return false
        save(Layout.sharedProfile(board.snapshot(), null, board.catalog))
        return true
    }
    function separate() {
        if (synced) save(Object.assign({}, shared, {enabled: false}))
    }
}
