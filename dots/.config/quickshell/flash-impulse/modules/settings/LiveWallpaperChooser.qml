pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Dialogs
import QtQuick.Layouts
import QtCore
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets

ColumnLayout {
    id: root
    Layout.fillWidth: true
    spacing: Impulse.tightGap
    readonly property string family: WallpaperSource.family
    readonly property var families: ["orbit", "moon", "earth", "mars", "saturn", "snowmountain", "geometry"]
        .filter(id => id === "orbit" || (id === "moon" ? WallpaperSource.sites.length > 0
            : WallpaperSource.packs.some(pack => pack.family === id)))
    readonly property var versions: WallpaperSource.packs.filter(pack => pack.family === family)
    readonly property var activePack: versions.find(pack => pack.key === WallpaperSource.choice?.pack.key) ?? versions[0]
    readonly property var labels: WallpaperNames.sites(family, activePack?.count)
    readonly property int activeSite: WallpaperSource.moon ? WallpaperSource.moonSite : WallpaperSource.choice?.site ?? 0
    readonly property int lunarSite: WallpaperSource.moonSite > 0 && WallpaperSource.moonSite <= 5
        ? WallpaperSource.moonSite
        : Number(Config.options.background.recentWallpapers.find(s => /^moon:[1-5]$/.test(s))?.slice(-1) ?? 4)
    readonly property bool stock: WallpaperSource.darkOrbit
        || WallpaperSource.safePath.endsWith("/assets/images/default_wallpaper.png")

    function select(id, number, pack) {
        const cfg = Config.options.background
        const last = WallpaperSource.choice
        // Orbit uses the legacy moonSite = 0. Keep the landing site even
        // when switching back via Orbit rather than another imported pack.
        const saved = cfg.recentWallpapers
        let recent = saved
        if (id === "orbit" && cfg.moonSite > 0)
            recent = ["moon:" + cfg.moonSite, ...recent.filter(s => !s.startsWith("moon:"))]
        if (last && last.pack.family !== id) {
            recent = [cfg.superWallpaper, ...recent.filter(s => !s.startsWith(last.pack.family + "-"))]
        }
        if (recent !== saved) cfg.recentWallpapers = recent.slice(0, 6)
        if (id === "orbit" || id === "moon") {
            cfg.moonSite = id === "moon" ? number : 0
            cfg.superWallpaper = ""
        } else if (pack) {
            cfg.superWallpaper = pack.key + ":" + Math.min(number, pack.count)
        }
    }
    function openPackages() {
        if (!WallpaperImport.busy) picker.open()
    }
    FileDialog {
        id: picker
        parentWindow: root.Window.window
        currentFolder: StandardPaths.writableLocation(StandardPaths.DownloadLocation)
        title: Translation.tr("Import wallpapers")
        fileMode: FileDialog.OpenFiles
        nameFilters: [Translation.tr("Wallpaper packages (*.apk *.zip *.APK *.ZIP)"), Translation.tr("All files (*)")]
        onAccepted: {
            const paths = []
            for (const file of selectedFiles) {
                const url = file.toString()
                if (url.startsWith("file:///")) paths.push(decodeURIComponent(FileUtils.trimFileProtocol(url)))
            }
            WallpaperImport.start(paths)
        }
    }

    ConfigSwitch {
        buttonIcon: "landscape"
        text: Translation.tr("Interactive wallpaper")
        checked: Config.options.background.interactive
        onClicked: Config.options.background.interactive = checked
        StyledToolTip {
            text: Translation.tr("Animate the built-in wallpapers on the desktop, lock screen and AOD.")
        }
    }
    ImpulseButton {
        visible: !root.stock && Config.options.background.interactive && !WallpaperSource.hidden
        Layout.fillWidth: true
        implicitHeight: Impulse.controlHeight
        colBackground: Impulse.field
        Accessible.name: Translation.tr("Use the default wallpaper to enable live scenes")
        onClicked: Wallpapers.apply(FileUtils.trimFileProtocol(Quickshell.shellPath(
            Impulse.dark ? "assets/images/default_wallpaper_dark.png" : "assets/images/default_wallpaper.png")))
        ImpulseText { anchors.centerIn: parent; width: parent.width - 24; horizontalAlignment: Text.AlignHCenter; text: parent.Accessible.name }
    }
    GridLayout {
        id: gallery
        Layout.fillWidth: true
        visible: WallpaperSource.live && root.families.length > 1
        columns: Math.min(root.families.length + 1, width >= 550 ? 4 : width >= 375 ? 3 : 2)
        rowSpacing: Impulse.iconGap
        columnSpacing: Impulse.iconGap
        Repeater {
            model: gallery.visible ? root.families : []
            delegate: WallpaperTile {
                required property string modelData
                readonly property var last: WallpaperSource.lastChoice(modelData)
                readonly property var pack: last?.pack ?? WallpaperSource.packs.find(p => p.family === modelData)
                readonly property int number: last ? last.site : modelData === "snowmountain" ? 0
                    : modelData === "moon" ? root.lunarSite
                    : modelData === "earth" ? 4 : modelData === "mars" ? 3 : 1
                label: WallpaperNames.family(modelData)
                preview: modelData === "orbit" ? WallpaperSource.safePath
                    : modelData === "moon" ? WallpaperSource.moonPreview(number)
                    : WallpaperSource.preview(pack?.key ?? "", number)
                toggled: root.family === modelData
                onClicked: if (!toggled) root.select(modelData, number, pack)
            }
        }
        ImpulseButton {
            id: add
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: 1
            enabled: !WallpaperImport.busy
            Accessible.name: Translation.tr("Import wallpapers")
            onClicked: root.openPackages()
            Rectangle {
                anchors.fill: parent
                anchors.margins: 3
                color: Impulse.field
                radius: Impulse.smallRadius
                opacity: add.hovered ? .3 : .8
                Behavior on opacity { ImpulseMove { time: 150 } }
            }
            Column {
                anchors.centerIn: parent
                spacing: Impulse.tightGap
                MaterialSymbol {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: WallpaperImport.busy ? "hourglass_top" : "add"
                    color: Impulse.accent
                    iconSize: 24
                }
                ImpulseText { text: "APK  /  ZIP"; font.pixelSize: 12; color: Impulse.muted }
            }
            StyledToolTip { text: add.Accessible.name }
        }
    }
    ImpulseButton {
        visible: !gallery.visible
        enabled: !WallpaperImport.busy
        Layout.fillWidth: true
        implicitHeight: Impulse.controlHeight
        colBackground: Impulse.field
        Accessible.name: Translation.tr("Import wallpapers")
        onClicked: root.openPackages()
        ImpulseText { anchors.centerIn: parent; text: Translation.tr("Import wallpapers") + "   ·   APK / ZIP" }
    }
    ImpulseText {
        visible: !!text
        Layout.fillWidth: true
        Layout.leftMargin: Impulse.iconGap
        text: WallpaperImport.message
        color: Impulse.muted
        font.pixelSize: 13
    }
    ImpulseText {
        visible: !!text && !WallpaperImport.busy
        Layout.fillWidth: true
        Layout.leftMargin: Impulse.iconGap
        text: WallpaperImport.error
        color: Impulse.danger
        font.pixelSize: 13
        wrapMode: Text.Wrap
    }
    ImpulseText {
        visible: gallery.visible && root.versions.length === 1
        Layout.fillWidth: true
        Layout.leftMargin: Impulse.iconGap
        text: visible ? root.versions[0]?.builds.join("  /  ") ?? "" : ""
        color: Impulse.muted
        font.pixelSize: 13
        wrapMode: Text.Wrap
    }
    Flow {
        id: releases
        visible: gallery.visible && root.versions.length > 1
        Layout.fillWidth: true
        Layout.topMargin: Impulse.gap
        spacing: Impulse.iconGap
        Repeater {
            model: releases.visible ? root.versions : []
            delegate: ImpulseButton {
                id: release
                required property var modelData
                readonly property string title: modelData.builds.join("  /  ")
                implicitWidth: Math.min(label.implicitWidth + 2 * Impulse.controlInset, releases.width)
                implicitHeight: Impulse.controlHeight
                toggled: modelData.key === root.activePack?.key
                Accessible.role: Accessible.RadioButton
                Accessible.name: title
                Accessible.checked: toggled
                onClicked: root.select(root.family, root.activeSite, modelData)
                ImpulseText {
                    id: label
                    anchors.centerIn: parent
                    width: parent.width - 2 * Impulse.controlInset
                    text: release.title
                    font.pixelSize: 13
                    color: release.toggled ? Impulse.accent : Impulse.muted
                }
                StyledToolTip { text: release.title }
            }
        }
    }
    GridLayout {
        id: locations
        visible: gallery.visible && root.labels.length > 0
        Layout.fillWidth: true
        Layout.bottomMargin: Impulse.gap
        columns: Math.min(root.labels.length, width >= 510 ? (root.labels.length === 8 ? 4 : root.labels.length === 6 ? 3 : 5)
            : width >= 365 ? 3 : 2)
        rowSpacing: Impulse.iconGap
        columnSpacing: Impulse.iconGap
        Repeater {
            model: locations.visible ? root.labels : []
            delegate: WallpaperTile {
                required property int index
                required property string modelData
                readonly property int number: root.family === "snowmountain" ? index : index + 1
                label: modelData
                compact: true
                automatic: number === 0
                preview: WallpaperSource.moon ? WallpaperSource.moonPreview(number)
                    : WallpaperSource.preview(root.activePack?.key ?? "", number)
                toggled: number === root.activeSite
                onClicked: root.select(root.family, number, root.activePack)
            }
        }
    }
}
