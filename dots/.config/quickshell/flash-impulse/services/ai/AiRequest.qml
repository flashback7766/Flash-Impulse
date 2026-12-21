pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import "providerProfiles.js" as Profiles

// Only the CLI bridge uses a script. HTTP requests are data on stdin, even
// for very large images. Read one header line and pass it to curl on fd 3.
// No credentials, chat text or attachment bytes in argv or the environment.
Process {
    id: root
    property string pendingInput: ""

    function start(args, input) {
        command = args
        pendingInput = input
        stdinEnabled = true
        running = true
    }

    function post(endpoint, payload, format, key, streaming = false, useBearer = false) {
        const prefix = useBearer ? "Authorization: Bearer " : format === "gemini" ? "x-goog-api-key: "
            : format === "anthropic" ? "x-api-key: " : "Authorization: Bearer "
        const header = key && Profiles.validKey(key) ? prefix + key : ""
        const args = ["bash", "-c",
            'IFS= read -r auth || exit 1; exec curl -q --globoff --no-buffer --silent --show-error --connect-timeout 15 --header @/dev/fd/3 3<<<"$auth" --data-binary @- "$@"',
            "flash-impulse", "-H", "Content-Type: application/json"]
        if (format === "anthropic") args.push("-H", "anthropic-version: 2023-06-01")
        if (Profiles.isLocal(endpoint)) args.push("--noproxy", "*")
        if (!streaming) args.push("--max-time", "45")
        args.push("--url", endpoint)
        start(args, header + "\n" + JSON.stringify(payload))
    }

    onRunningChanged: {
        if (!running || !pendingInput) return
        write(pendingInput)
        pendingInput = ""
        stdinEnabled = false
    }
}
