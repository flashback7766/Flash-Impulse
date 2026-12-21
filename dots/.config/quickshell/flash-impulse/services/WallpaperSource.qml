pragma Singleton
import Quickshell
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
    readonly property bool orbit: Config.options.background.interactive && !video
        && (darkOrbit || safePath.endsWith("/assets/images/default_wallpaper.png"))
    // Finite lock transitions can play over a game. Keep gameplay,
    // pointer tracking and the compositor on their original motion policy.
    readonly property bool animateLock: Impulse.motion || (GameMode.active && orbit)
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
