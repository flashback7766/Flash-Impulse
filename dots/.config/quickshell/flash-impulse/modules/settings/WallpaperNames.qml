pragma Singleton
import Quickshell
import qs.services

Singleton {
    function family(id) {
        switch (id) {
        case "earth": return Translation.tr("Earth")
        case "mars": return Translation.tr("Mars")
        case "moon": return Translation.tr("Moon")
        case "saturn": return Translation.tr("Saturn")
        case "snowmountain": return Translation.tr("Snow Mountain")
        case "geometry": return Translation.tr("Geometry")
        default: return "Orbit"
        }
    }
    function sites(id, count) {
        switch (id) {
        case "earth": return [Translation.tr("Cove"), Translation.tr("Terraces"), Translation.tr("Ice"),
            Translation.tr("Shipwreck"), Translation.tr("Ridge")]
        case "mars": return [Translation.tr("Highlands"), Translation.tr("Canyon"), Translation.tr("Crater"),
            Translation.tr("Valley"), Translation.tr("Dunes")]
        case "saturn":
            if (count === 3)
                return [Translation.tr("Rings"), Translation.tr("Orbit view"), Translation.tr("Polar view")]
            return [Translation.tr("Ring arc"), Translation.tr("Wide orbit"), Translation.tr("Ring plane"),
                Translation.tr("Polar view"), Translation.tr("Crescent"), Translation.tr("Outer rings")]
        case "geometry": return [Translation.tr("Rose"), Translation.tr("Glacier")]
        case "snowmountain": return [Translation.tr("Local time"), Translation.tr("Dawn"), Translation.tr("Morning"),
            Translation.tr("Noon"), Translation.tr("Golden hour"), Translation.tr("Sunset"),
            Translation.tr("Twilight"), Translation.tr("Night")]
        case "moon": return [1, 2, 3, 4, 5].map(i => Translation.tr("Moon %1").arg(i))
        default: return []
        }
    }
    readonly property string current: WallpaperSource.family
    readonly property string detail: {
        const labels = sites(current, WallpaperSource.choice?.pack.count)
        if (current === "moon") return Translation.tr("Landing site %1").arg(WallpaperSource.moonSite)
        if (current === "snowmountain") return (WallpaperSource.choice?.site === 0 ? labels[0] + "   ·   " : "")
            + (labels[WallpaperSource.site] ?? "")
        return labels[WallpaperSource.site - 1] ?? ""
    }
}
