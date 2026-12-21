pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// Local only. A short-lived worker amortizes interpreter startup across the
// tools in one reply. Each result belongs to one request and one mode.
Scope {
    id: root
    required property string mode
    property int serial: 0
    property var pending: null
    readonly property bool checking: !!pending
    onModeChanged: if (pending) finish({reason: "mode"})

    function reason(code) {
        switch (code) {
        case "read": return Translation.tr("Local check · read only")
        case "diagnostic": return Translation.tr("Local check · privileged diagnostic without a password prompt")
        case "adjust": return Translation.tr("Local check · reversible setting within limits")
        case "summary": return Translation.tr("Process names only · arguments hidden")
        case "trusted": return Translation.tr("Approved for this file and chat")
        case "private": return Translation.tr("The output may contain private data")
        case "changes": return Translation.tr("This can change files or system settings")
        case "privilege": return Translation.tr("This action needs elevated privileges")
        case "path": return Translation.tr("Check the target file and its location")
        case "scope": return Translation.tr("The search may include personal files")
        case "pipeline": return Translation.tr("Review the commands receiving this output")
        case "syntax": return Translation.tr("The shell can expand or redirect part of this command")
        case "external": return Translation.tr("An external tool controls this action")
        case "default": return Translation.tr("Default mode asks before running a command")
        case "yolo": return Translation.tr("Approved in Yolo mode")
        case "unavailable": return Translation.tr("Local check unavailable. Review before running.")
        case "mode": return Translation.tr("Permission mode changed. Review this action.")
        default: return Translation.tr("The local check could not verify this action")
        }
    }

    function cancel() {
        deadline.stop()
        pending = null
        if (worker.running) idle.restart()
    }
    function finish(result) {
        const request = pending
        if (!request) return
        cancel()
        const allow = result?.decision === "allow" && request.mode === root.mode
            && (request.mode === "yolo" || (request.mode === "auto"
                && ["read", "diagnostic", "adjust", "summary", "trusted"].includes(result.reason)
                && (request.kind !== "run_shell_command" || !!result.script || !!result.ticket)))
        request.callback(allow, root.reason(result?.reason), result)
    }
    function evaluate(kind, command, pattern, callback, options = {}) {
        if (pending) {
            callback(false, reason("unavailable"), {})
            return
        }
        idle.stop()
        const data = {kind, command, pattern, mode, id: ++serial, value: options.value,
            offset: options.offset, limit: options.limit, grants: options.grants ?? []}
        pending = {id: data.id, mode, kind, callback, data: JSON.stringify(data) + "\n"}
        deadline.restart()
        if (worker.running) flush()
        else worker.running = true
    }
    function flush() {
        if (!pending?.data) return
        worker.write(pending.data)
        pending.data = ""
    }
    Timer {
        id: deadline
        interval: 1800
        onTriggered: {
            worker.running = false
            root.finish({reason: "unavailable"})
        }
    }
    Timer {
        id: idle
        interval: 10000
        onTriggered: if (!root.pending) worker.running = false
    }
    Process {
        id: worker
        command: ["/usr/bin/python3", "-I", "-S", Quickshell.shellPath("scripts/ai/command_guard.py")]
        stdinEnabled: true
        onRunningChanged: if (running) root.flush()
        onExited: if (root.pending) root.finish({reason: "unavailable"})
        stdout: SplitParser {
            onRead: line => {
                let result
                try { result = JSON.parse(line) } catch (e) { root.finish({reason: "unavailable"}); return }
                if (result?.id === root.pending?.id) root.finish(result)
            }
        }
    }
}
