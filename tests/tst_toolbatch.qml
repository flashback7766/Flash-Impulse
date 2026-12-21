import QtQuick
import QtTest
import "../dots/.config/quickshell/flash-impulse/services/ai" as Tools

TestCase {
    id: suite
    name: "ToolBatch"
    property var started
    property var reviewed
    property var outputs
    property int finishes: 0

    Tools.ToolBatch {
        id: batch
        checking: false
        onPrepare: job => {
            suite.reviewed = [...suite.reviewed, job.id]
            if (job.kind === "ask") return
            batch.schedule(job.message, job.kind !== "write", current => {
                suite.started = [...suite.started, current.id]
                if (current.kind === "sync") batch.finish(current.message, current.id)
            })
        }
        onCompleted: results => {
            suite.finishes++
            suite.outputs = results.map(job => job.output)
        }
    }

    function init() {
        started = []
        reviewed = []
        outputs = []
        finishes = 0
    }
    function cleanup() {
        batch.cancel()
        batch.checking = false
    }
    function begin(kinds) {
        const group = kinds.map((kind, id) => ({kind, id, message: {}, phase: "new"}))
        batch.begin(group)
        return group
    }
    function finish(job) {
        batch.finish(job.message, "result " + job.id)
    }
    function test_outOfOrder() {
        const group = begin(["read","read","read","read","read","read"])
        tryCompare(suite, "started", [0,1,2,3])
        finish(group[3])
        finish(group[2])
        tryCompare(suite, "started", [0,1,2,3,4,5])
        for (const i of [1,0,5,4,4]) finish(group[i])
        tryCompare(suite, "finishes", 1)
        compare(outputs, group.map(job => "result " + job.id))
        verify(!batch.active)
    }
    function test_waitForWriteAndReview() {
        const group = begin(["read","write","read","ask","sync"])
        tryCompare(suite, "started", [0])
        compare(reviewed, [0,1])
        finish(group[0])
        tryCompare(suite, "started", [0,1])
        compare(reviewed, [0,1])
        finish(group[1])
        tryCompare(suite, "started", [0,1,2])
        finish(group[2])
        batch.finish(group[3].message, "denied")
        tryCompare(suite, "finishes", 1)
        compare(started, [0,1,2,4])
        compare(outputs, ["result 0","result 1","result 2","denied","4"])
    }
    function test_cancelAndReuse() {
        const old = begin(["read","read","write"])
        tryCompare(suite, "started", [0,1])
        batch.cancel()
        batch.checking = true
        const group = begin(["read"])
        finish(old[0])
        wait(10)
        compare(finishes, 0)
        compare(started, [0,1])
        batch.checking = false
        tryCompare(suite, "started", [0,1,0])
        finish(group[0])
        finish(old[1])
        tryCompare(suite, "finishes", 1)
        compare(outputs, ["result 0"])
    }
}
