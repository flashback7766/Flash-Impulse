pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import "providerProfiles.js" as Profiles

// Only the CLI bridge uses a script. HTTP requests are data on stdin, even
// for very large images. Read two header lines and pass them to curl on fd 3.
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

    function post(endpoint, payload, format, key, streaming = false, useBearer = false, chatId = "") {
        const prefix = useBearer ? "Authorization: Bearer " : format === "gemini" ? "x-goog-api-key: "
            : format === "anthropic" ? "x-api-key: " : "Authorization: Bearer "
        const header = key && Profiles.validKey(key) ? prefix + key.trim() : ""
        // Keep the routing ID stable across retries, tool turns and reopened chats.
        // Never expose the chat file name or the user's title on the wire.
        const route = Profiles.goSessionHeader(endpoint, chatId ? Qt.md5("flash-impulse-go/" + chatId) : "")
        const args = ["bash", "-c",
            'IFS= read -r auth && IFS= read -r route || exit 1; exec curl -q --globoff --no-buffer --silent --show-error --connect-timeout 15 --header @/dev/fd/3 3<<<"$auth\n$route" --data-binary @- "$@"',
            "flash-impulse", "--user-agent", "Flash-Impulse/1.0", "-H", "Content-Type: application/json"]
        if (format === "anthropic") args.push("-H", "anthropic-version: 2023-06-01")
        if (Profiles.isLocal(endpoint)) args.push("--noproxy", "*")
        if (!streaming) args.push("--max-time", "45")
        args.push("--url", endpoint)
        start(args, header + "\n" + route + "\n" + JSON.stringify(payload))
    }

    onRunningChanged: {
        if (!running || !pendingInput) return
        write(pendingInput)
        pendingInput = ""
        stdinEnabled = false
    }
}
