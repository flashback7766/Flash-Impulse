pragma ComponentBehavior: Bound
import QtQuick

// One response can contain multiple calls. Keep their UI order and wire order
// independent of completion order. The command reviewer remains single-flight.
QtObject {
    id: batch
    required property bool checking
    property var jobs: []
    readonly property bool active: jobs.length > 0
    readonly property int concurrency: 4
    signal prepare(var job)
    signal completed(var results)

    function begin(entries) {
        jobs = entries
        Qt.callLater(pump)
    }

    function lookup(message) {
        return jobs.find(job => job.message === message)
    }

    function schedule(message, parallel, handler) {
        const job = lookup(message)
        if (!job || job.phase !== "waiting") return
        job.parallel = parallel
        job.run = handler
        job.phase = "ready"
        Qt.callLater(pump)
    }

    function finish(message, output, privateResult = null) {
        const job = lookup(message)
        if (!job || job.phase === "done") return
        job.output = String(output ?? "")
        job.privateResult = privateResult
        job.phase = "done"
        job.run = null
        job.process = null
        Qt.callLater(pump)
    }

    function cancel() {
        const pending = jobs
        jobs = []
        for (const job of pending) {
            job.privateResult = null
            if (job.phase === "done") continue
            if (job.process) {
                job.process.cancelled = true
                job.process.running = false
                job.process.destroy()
            }
            const msg = job.message
            if (!msg) continue
            msg.commandArgs = null
            msg.readOffer = null
            msg.functionPending = false
            msg.askPending = false
            msg.pendingToolQueries = []
            if (msg.commandState) msg.commandState = "rejected"
        }
    }

    function clearPrivate() {
        for (const job of jobs) job.privateResult = null
    }

    onCheckingChanged: if (!checking && active) Qt.callLater(pump)

    function pump() {
        if (!active) return
        const group = jobs
        // Prompt for each operation individually. A second check must not
        // overwrite the callback for the first one in the warm worker.
        for (const job of group) {
            if (checking || group !== jobs) break
            if (job.phase === "new") {
                job.phase = "waiting"
                prepare(job)
            }
            // A preceding write can invalidate a path or a file-version
            // grant. Do not review the next operation until it has settled.
            if (job.phase !== "done" && !job.parallel) break
        }
        if (group !== jobs) return
        if (group.every(job => job.phase === "done")) {
            jobs = []
            completed(group)
            return
        }
        // A write or an unclassified command separates groups of reads.
        // Never speculatively execute beyond it, even in automatic mode.
        let running = 0
        for (const job of group) {
            if (group !== jobs || running >= concurrency) break
            if (job.phase === "done") continue
            if (job.phase === "new" || job.phase === "waiting") break
            if (!job.parallel && running) break
            if (job.phase === "ready") {
                job.phase = "running"
                const run = job.run
                job.run = null
                try {
                    run(job)
                } catch (error) {
                    console.warn("[AI] Tool launch failed:", job.call.name)
                    job.message.commandState = "failed"
                    job.message.commandExitCode = 1
                    finish(job.message, "Tool failed to start.")
                }
            }
            if (job.phase === "running") {
                if (!job.parallel) break
                running++
            }
        }
    }
}
