pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.common
import qs.modules.common.functions
import "SuperWallpapers.js" as Super

// Use the same still and safety policy on every surface, including video
// thumbnails. The desktop may still be showing the preceding image while loading.
Singleton {
    readonly property string path: Config.options.background.wallpaperPath
    readonly property bool video: /\.(mp4|webm|mkv|avi|mov)$/i.test(path)
    readonly property string still: video ? Config.options.background.thumbnailPath : path
    readonly property bool hidden: sensitive(still)
    readonly property string safePath: hidden ? "" : still
    readonly property bool darkOrbit: safePath.endsWith("/assets/images/default_wallpaper_dark.png")
    readonly property bool live: Config.options.background.interactive && !video
        && (darkOrbit || safePath.endsWith("/assets/images/default_wallpaper.png"))
    // The package is optional. A missing or invalid manifest keeps Orbit.
    readonly property string dataDir: (Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share")
        + "/flash-impulse"
    readonly property string moonDir: dataDir + "/moon"
    readonly property string libraryDir: dataDir + "/wallpapers"
    FileView {
        id: library
        path: libraryDir + "/library.json"
        printErrors: false
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
    }
    // Settings runs separately. A first import can create the directory
    // itself, before which there was nothing the file watcher could watch.
    readonly property int revision: Config.options.background.wallpaperRevision
    onRevisionChanged: {
        library.reload()
        manifest.reload()
        if (motion.path) {
            motion.resolved = ""
            motion.reload()
        }
    }
    readonly property var packs: Super.library(library.text())
    readonly property string selection: Config.options.background.superWallpaper
    readonly property var choice: Super.choice(packs, selection)
    function lastChoice(id: string): var {
        if (choice?.pack.family === id) return choice
        const saved = Config.options.background.recentWallpapers.find(s => s.startsWith(id + "-"))
        return saved ? Super.choice(packs, saved) : null
    }
    readonly property bool superScene: live && !!choice
    readonly property bool imported: moon || superScene
    readonly property string family: moon ? "moon" : superScene ? choice.pack.family : "orbit"
    readonly property int mountainPhase: Super.mountainPhase(DateTime.clock.date)
    readonly property int site: moon ? moonSite : superScene ? choice.site || mountainPhase : 0
    readonly property string sceneId: superScene
        ? choice.pack.key + ":" + site + ":" + (darkOrbit ? "dark" : "light") + ":" + revision : ""
    FileView {
        id: motion
        // A new path is visible before its read completes. The scene loader
        // must not select a renderer using the previous pack's timestamps.
        property string resolved: ""
        property var parsed: null
        path: superScene ? libraryDir + "/" + choice.pack.key + "/motion"
            + (family === "geometry" || family === "snowmountain" ? "" : "-" + site) + ".json" : ""
        printErrors: false
        preload: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            parsed = Super.tracks(text(), family)
            resolved = path
        }
        onLoadFailed: {
            parsed = null
            resolved = path
        }
    }
    readonly property bool motionReady: !motion.path || motion.resolved === motion.path
    readonly property var tracks: motion.path && motionReady ? motion.parsed : null
    FileView {
        id: manifest
        path: moonDir + "/moon.json"
        printErrors: false
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
    }
    readonly property var lunarData: {
        try {
            const data = JSON.parse(manifest.text() || "{}")
            if (data.version === 1 && Array.isArray(data.sites) && data.sites.length === 5
                && data.sites.every(s => Number.isFinite(s?.span) && s.span >= 0.5 && s.span <= 1.5
                    && Array.isArray(s.basis) && s.basis.length === 3
                    && s.basis.every(v => Array.isArray(v) && v.length === 3 && v.every(Number.isFinite))))
                return data
        } catch (_) {}
        return null
    }
    readonly property var sites: lunarData?.sites ?? []
    readonly property bool hasSatellite: lunarData?.satellite === true
    readonly property int moonSite: Config.options.background.moonSite
    readonly property bool moon: live && !selection && moonSite > 0 && moonSite <= sites.length
    // A static consumer (thumbnail, color sampler or software renderer)
    // sees the selected artwork, even when the theme path still names Orbit.
    readonly property string poster: moon ? moonPreview(moonSite)
        : live && choice ? preview(choice.pack.key, choice.site)
        : safePath.startsWith("/") ? "file://" + safePath : safePath
    function preview(key: string, number: int): string {
        const pack = packs.find(item => item.key === key)
        if (!pack || number > pack.count || (number === 0 && pack.family !== "snowmountain")) return ""
        return "file://" + libraryDir + "/" + key + "/preview-" + (number || mountainPhase)
            + (darkOrbit ? "-dark.jpg" : "-light.jpg")
    }
    function moonPreview(number: int): string {
        return "file://" + moonDir + "/preview-" + number + (darkOrbit ? "-dark.jpg" : "-light.jpg")
    }

    // Finite lock transitions can play over a game. Keep gameplay,
    // pointer tracking and the compositor on their original motion policy.
    readonly property bool animateLock: Impulse.motion || (GameMode.active && live)
    function lockMs(normal: int): int {
        return animateLock ? Impulse.scaledMs(normal) : 0
    }
    function sensitive(file) {
        const policy = Config.options.workSafety
        return !!file && policy.enable.wallpaper
            && StringUtils.stringListContainsSubstring(file.toLowerCase(), policy.triggerCondition.fileKeywords)
            && StringUtils.stringListContainsSubstring(Network.networkName.toLowerCase(), policy.triggerCondition.networkNameKeywords)
    }
}
