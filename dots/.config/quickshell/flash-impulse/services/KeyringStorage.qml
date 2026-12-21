pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    signal dataChanged()
    property bool loaded: false
    property bool busy: false
    property string problem: ""
    property var keyringData: ({})
    property var queue: []
    property var batch: []
    property bool unlockRequested: false
    readonly property bool unsaved: queue.length > 0 || batch.length > 0

    // Keep a typed key usable in this session while Secret Service is
    // loading or locked. A read completing later cannot undo a newer edit.
    function overlay(data, changes) {
        const next = Object.assign({}, data)
        for (const change of changes) {
            const [section, slot] = change.path
            next[section] = Object.assign({}, next[section])
            next[section][slot] = change.value
        }
        return next
    }

    function setNestedField(path, value) {
        if (path.length !== 2 || !path[1] || path[1] in Object.prototype) return
        const change = {path, value}
        keyringData = overlay(keyringData, [change])
        queue = queue.filter(c => c.path[0] !== path[0] || c.path[1] !== path[1]).concat(change)
        Qt.callLater(root.processQueue)
    }

    function fetchKeyringData(unlock = false) {
        if (unlock) unlockRequested = true
        if (!busy) processQueue()
    }

    function processQueue() {
        if (busy) return
        busy = true
        batch = queue
        queue = []
        worker.stdinEnabled = true
        worker.running = true
    }

    function finish(reply) {
        const again = queue.length > 0 || unlockRequested
        const edited = batch.length > 0
        if (reply?.status === "ok" && reply.data) {
            keyringData = overlay(reply.data, queue)
            problem = ""
            const notify = loaded && edited
            loaded = true
            if (notify) dataChanged()
        } else {
            // Never save an empty replacement after an I/O or parsing error.
            queue = batch.concat(queue)
            problem = reply?.status || "unavailable"
        }
        batch = []
        busy = false
        if (again) Qt.callLater(root.processQueue)
    }

    Process {
        id: worker
        command: ["/usr/bin/timeout", "30", "/usr/bin/python3", "-I",
            Quickshell.shellPath("scripts/keyring/storage.py")]
        onRunningChanged: if (running) {
            write(JSON.stringify({changes: root.batch, unlock: root.unlockRequested}))
            root.unlockRequested = false
            stdinEnabled = false
        }
        stdout: StdioCollector {
            onStreamFinished: {
                let reply
                try { reply = JSON.parse(text) } catch (e) { reply = null }
                root.finish(reply)
            }
        }
    }
}
