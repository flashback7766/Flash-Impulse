pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

Process {
    id: lookup
    required property string query
    required property bool fetch
    property bool cancelled: false
    signal finished(string result)
    command: ["bash", Quickshell.shellPath(fetch ? "scripts/ai/fetch-url-venv.sh" : "scripts/ai/web-search-venv.sh"),
        query, fetch ? "--max-chars" : "--max-results", fetch ? "6000" : "6"]
    stdout: StdioCollector { id: output }
    onExited: if (!cancelled) finished(lookup.format(output.text))

    function format(text) {
        try {
            const data = JSON.parse(text)
            if (fetch) {
                if (data.error) return Translation.tr("Could not read %1: %2").arg(query).arg(data.error)
                if (!data.text) return Translation.tr("%1 returned no readable text.").arg(query)
                return (data.title || query) + "\n" + data.url + "\n\n" + data.text
                    + (data.truncated ? "\n\n" + Translation.tr("[truncated]") : "")
            }
            if (data.error) return Translation.tr("Search failed: %1").arg(data.error)
            if (!data.results?.length) return Translation.tr("No results found for \"%1\".").arg(query)
            const lines = data.results.map((r, i) => (i + 1) + ". " + r.title + "\n   " + r.url + "\n   " + r.snippet)
            return Translation.tr("Search results for \"%1\":\n\n%2").arg(query).arg(lines.join("\n\n"))
                + "\n\n" + Translation.tr("Use fetch_url on whichever of these actually answers the question — the snippets above are previews, not the page.")
        } catch (e) {
            return fetch ? Translation.tr("Could not read %1: the helper returned nothing usable.").arg(query)
                : Translation.tr("Search failed: the helper returned nothing usable.")
        }
    }
}
