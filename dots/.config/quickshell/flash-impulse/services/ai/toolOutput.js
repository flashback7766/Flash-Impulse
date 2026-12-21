// Last line of defence for diagnostics such as journalctl. Do not keep the
// original line anywhere in QML state. This cannot recognise arbitrary secrets.
function scrub(state, line) {
    const hidden = "[redacted]"
    if (state.inKey || /-----BEGIN [A-Z0-9 ]*PRIVATE KEY-----/.test(line)) {
        state.inKey = !/-----END [A-Z0-9 ]*PRIVATE KEY-----/.test(line)
        return hidden
    }
    if (!line) return line
    // Cut at the start of a value rather than guessing where a quoted string
    // ends. This also covers a tool adding line numbers to a file listing.
    return line.replace(/((?:\b(?:proxy-)?authorization|\b(?:set-)?cookie|\b(?:\w*[_-])?(?:passwd|password|secret|api[_-]?key|auth[_-]?token|access[_-]?token|refresh[_-]?token|token|private[_-]?key|session[_-]?id))["']?\s*[:=]\s*).*/i, "$1" + hidden)
        .replace(/(\b(?:basic|bearer)\s+|--(?:token|password|api-key|secret)\s+).*/i, "$1" + hidden)
        .replace(/(\b[a-z][a-z0-9+.-]{0,20}:\/\/)[^\s/@:]+:[^\s/@]+@/gi, "$1" + hidden + "@")
        .replace(/\b(?:sk-[a-zA-Z0-9_-]{16,}|gh[pousr]_[a-zA-Z0-9_]{16,}|github_pat_[a-zA-Z0-9_]{16,}|AIza[\w-]{30,}|eyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+)\b/g, hidden)
}
