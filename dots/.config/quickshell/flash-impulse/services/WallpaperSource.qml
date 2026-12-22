pragma Singleton
import Quickshell
import Quickshell.Io
import qs.modules.common
import qs.modules.common.functions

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
    readonly property string moonDir: (Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share")
        + "/flash-impulse/moon"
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
    readonly property bool moon: live && moonSite > 0 && moonSite <= sites.length
    // A static consumer (thumbnail, color sampler or software renderer)
    // sees the selected artwork, even when the theme path still names Orbit.
    readonly property string poster: moon ? moonPreview(moonSite) : safePath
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
