pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "toolOutput.js" as ToolOutput

// One process and one redaction state per active command. Neither partial
// output nor the permission ticket can be picked up by a sibling action.
AiRequest {
    id: task
    required property AiMessageData message
    property string collected: ""
    property string privateScope: ""
    property var scrubber: null
    property bool cancelled: false
    signal finished(int code, string text, string scope)

    function launch(args, decision, grant) {
        const name = message.functionName
        privateScope = grant?.scope ?? ""
        scrubber = decision && decision.reason !== "yolo" && !grant ? {} : null
        collected = decision?.reason === "summary" ? "[Process arguments hidden]\n" : ""
        if (name === "run_shell_command" && !grant) {
            const launcher = ["/usr/bin/env", "-u", "BASH_ENV", "-u", "RIPGREP_CONFIG_PATH",
                "-u", "NODE_OPTIONS", "-u", "MAKEFLAGS", "-u", "MAKEFILES", "-u", "SHELLOPTS"]
            if (decision?.script) launcher.push("PATH=/usr/bin:/bin", "/usr/bin/timeout", "-k", "2", "12")
            launcher.push("/usr/bin/bash", "--noprofile", "--norc", "-s")
            start(launcher, "exec 2>&1\n" + (decision?.script ? "set -o pipefail\n" : "")
                + (decision?.script || args.command) + "\n")
        } else {
            const payload = {kind: name, args, path: decision?.path ?? "", auto: !!decision?.path, grant}
            start(["/usr/bin/python3", "-I", "-S", Quickshell.shellPath("scripts/ai/file_tool.py")],
                JSON.stringify(payload))
        }
    }

    stdout: SplitParser {
        onRead: output => {
            if (!task.message || task.cancelled) return
            const text = output.slice(0, 16384).replace(/\u001b\[[0-9;]*[a-zA-Z]/g, "")
            task.collected += (task.scrubber ? ToolOutput.scrub(task.scrubber, text) : text) + "\n"
            if (task.collected.length > 8000)
                task.collected = "[...truncated...]\n" + task.collected.slice(-8000)
            if (!task.privateScope && !tail.running) tail.start()
        }
    }
    property Timer tail: Timer {
        interval: 65
        onTriggered: if (task.message && !task.cancelled && !task.privateScope)
            task.message.commandOutput = task.collected.trim().split("\n").slice(-8).join("\n")
    }
    onExited: (exitCode, exitStatus) => {
        tail.stop()
        if (!cancelled) finished(exitStatus === 0 ? exitCode : -1, collected, privateScope)
        collected = ""
    }
}
