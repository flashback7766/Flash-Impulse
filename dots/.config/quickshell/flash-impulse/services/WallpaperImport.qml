pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.common

// Settings can navigate away from the page while an import is in progress.
Singleton {
    id: root
    readonly property bool busy: job.running
    property string message: ""
    property string error: ""
    property string diagnostic: ""
    property int total: 0
    property int finished: 0
    property int position: 1
    property string release: ""

    function start(paths) {
        if (busy || paths.length === 0) return
        error = ""
        diagnostic = ""
        message = Translation.tr("Preparing wallpapers…")
        release = ""
        finished = 0
        position = 1
        total = paths.length
        job.exec(["env", "uv", "run", "--no-build", "--no-project",
            Quickshell.shellPath("scripts/wallpapers/import_wallpaper.py"), "--", ...paths])
    }
    Process {
        id: job
        stdout: SplitParser {
            onRead: line => {
                const batch = line.match(/^Package (\d+)\/\d+$/)
                if (batch) {
                    root.position = Number(batch[1])
                    root.release = ""
                    root.message = Translation.tr("Importing %1 of %2").arg(root.position).arg(root.total)
                    return
                }
                if (/^(Already installed|Installed) · /.test(line)) {
                    root.finished++
                    return
                }
                if (line.includes(" · ")) root.release = line.split(" · ")[1]
                const step = line.match(/(\d+)\/(\d+)$/)
                root.message = Translation.tr("Importing %1 of %2").arg(root.position)
                    .arg(root.total) + "   ·   " + root.release + (step ? "   ·   " + step[0] : "")
            }
        }
        stderr: SplitParser {
            onRead: line => {
                // uv and the GPU driver also print non-fatal diagnostics.
                // A successful second file must not hide the first error.
                const prefix = "Import failed · "
                if (line.startsWith(prefix)) {
                    const detail = line.slice(prefix.length, prefix.length + 240)
                    if (root.error.length < 480) root.error += (root.error ? "\n" : "") + detail
                } else if (line.trim()) root.diagnostic = line.trim().slice(0, 240)
            }
        }
        onExited: code => {
            if (root.finished) Config.options.background.wallpaperRevision++
            root.message = Translation.tr("Packages ready — %1 of %2").arg(root.finished).arg(root.total)
            if (!code) root.error = ""
            else if (code === 127) root.error = Translation.tr("Install uv to import wallpaper packages.")
            else if (!root.error) root.error = root.diagnostic || Translation.tr("Import failed. See the wallpaper guide.")
        }
    }
}
