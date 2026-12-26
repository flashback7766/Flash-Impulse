pragma ComponentBehavior: Bound
import QtQuick
import qs
import QtQuick.Effects
import qs.services
import qs.modules.common
import qs.modules.ii.background

// Wallpaper and time stay on the same secured surface through authentication.
// The lock-only effects must weigh zero on a direct desktop ↔ AOD transition.
Item {
    id: root
    required property string output
    required property real locked
    required property real ambient
    property bool interactive: false
    property bool frozen: false
    property var viewpoint: GlobalStates.wallpaperCamera
    property point aim: Qt.point(width / 2, height / 2)
    function ripple(at) {
        if (interactive && orbit.item) orbit.item.ripple(at.x - landscape.x, at.y - landscape.y)
    }
    property var departure: []
    property real desktopLevel: 0
    property vector2d desktopTilt: Qt.vector2d(0, 0)
    readonly property real handoff: Impulse.phase(desktopLevel, 0, 1)
    readonly property rect clockBox: clock.bounds
    readonly property bool gpu: GraphicsInfo.api !== GraphicsInfo.Software
    readonly property bool live: gpu && WallpaperSource.live && !failed
    // The first frame of a new lock window can still be the gallery poster.
    readonly property bool flightReady: !live || !WallpaperSource.superScene
        || orbit.item?.imported === true || orbit.item?.loading === false
    readonly property bool dimOnly: !WallpaperSource.safePath
    readonly property bool dark: dimOnly || (live ? WallpaperSource.darkOrbit : Impulse.dark)
    // The sky above a planet stays dark even when the desktop uses the
    // daylight texture. Keep a transparent clock legible in that sky.
    readonly property bool darkSky: live && WallpaperSource.superScene && (
        WallpaperSource.family === "snowmountain" ? WallpaperSource.site >= 5 || WallpaperSource.site === 1
        : WallpaperSource.family === "geometry" ? dark : true)
    readonly property real activeLock: Impulse.phase(locked - ambient, 0, 1)
    readonly property real blur: !Config.options.lock.minimal && Config.options.lock.blur.enable && gpu && !(GameMode.active && Config.options.gameMode.disableBlur)
        ? Math.max(0, Math.min(1, Config.options.lock.blur.radius / 300)) * activeLock : 0
    // Imported scenes zoom inside the shader at the physical output size.
    readonly property real zoom: live && WallpaperSource.imported ? 1 : Math.max(1, Config.options.background.parallax.workspaceZoom)
    readonly property real extra: Config.options.lock.minimal ? 1 : Math.max(1, Config.options.lock.blur.extraZoom)
    // Keep the vertical composition on ultra-wide displays. The desktop
    // still uses cover, so both ends of the hand-off agree exactly.
    readonly property real framing: Math.min(1, height * 1.6 / Math.max(1, width))
    property bool failed: false

    Rectangle {
        anchors.fill: parent
        color: root.dark ? "#101216" : "#e5e0d2"
    }

    Item {
        id: landscape
        anchors.centerIn: parent
        // Orbit on the desktop uses fractional cover geometry. Rounding
        // its offset here can move thin edges by a pixel at handoff.
        anchors.alignWhenCentered: !root.live
        width: root.live ? parent.width * root.zoom : Math.round(parent.width * root.zoom)
        height: root.live ? parent.height * root.zoom : Math.round(parent.height * root.zoom)
        scale: root.live ? 1 : 1 + (root.extra - 1) * root.activeLock
        Loader {
            id: orbit
            anchors.fill: parent
            active: root.live
            sourceComponent: Orbit {
                fadePoster: !WallpaperSource.superScene
                lockProgress: root.locked
                ambient: root.ambient
                framing: root.framing
                viewpoint: root.viewpoint
                softness: root.blur
                // Ease the exposure just under the dial when a bright
                // crater passes behind it. Follow a custom clock position.
                clockArea: Qt.vector4d(clock.x + clock.cx, clock.y + clock.cy,
                    clock.box.w, clock.box.h)
                clockShade: imported ? root.activeLock * (1 - clock.tint)
                    * (clock.invertInk ? clock.skyInk : 1) : 0
                interactive: root.interactive
                pointer: Qt.vector2d(depthX + (root.desktopTilt.x - depthX) * root.handoff,
                    depthY + (root.desktopTilt.y - depthY) * root.handoff)
                aim: Qt.point(root.aim.x - landscape.x, root.aim.y - landscape.y)
                // The release layer already caches the whole scene.
                layer.enabled: !root.frozen
                onStatusChanged: if (status === ShaderEffect.Error) root.failed = true
            }
        }
        Image {
            anchors.fill: parent
            source: root.live ? "" : WallpaperSource.poster
            sourceSize: Qt.size(width, height)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: false
        }
    }

    // Blur a downsampled view. The high-resolution original underneath keeps
    // the edges clear at the start and end of the transition.
    Loader {
        id: blurLayer
        anchors.fill: parent
        active: !WallpaperSource.imported && root.blur > 0.001
        opacity: Math.min(1, root.blur * (root.live ? 1.5 : 6))
        sourceComponent: Item {
            ShaderEffectSource {
                id: small
                visible: false
                width: Math.max(1, Math.round(parent.width * 0.30))
                height: Math.max(1, Math.round(parent.height * 0.30))
                sourceItem: landscape
                textureSize: Qt.size(width, height)
                smooth: true
            }
            MultiEffect {
                anchors.fill: parent
                scale: landscape.scale * root.zoom
                autoPaddingEnabled: false
                source: small
                blurEnabled: true
                blurMax: 48
                blur: Math.sqrt(root.blur)
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        visible: !root.live
        color: root.dark ? "#14161a" : "#f4f1eb"
        opacity: (root.dimOnly ? 0 : Config.options.lock.minimal ? 0.12 : 0.39) * root.activeLock
    }
    Rectangle {
        anchors.fill: parent
        visible: !root.live
        color: "black"
        opacity: root.ambient * (root.dimOnly ? 1 : 0.94)
    }
    Loader {
        active: root.departure.length > 0 && root.desktopLevel > 0
        z: 1
        anchors.fill: parent
        enabled: false
        sourceComponent: LockDeparture {
            parts: root.departure
            level: root.desktopLevel
            wallpaper: root.gpu && !root.dimOnly ? landscape : null
        }
    }
    LockClock {
        id: clock
        output: root.output
        locked: root.activeLock
        ambient: root.ambient
        skyInk: root.darkSky && tint < .5 ? Impulse.phase(root.locked, .15, .65) : 0
        skyPhase: root.live && WallpaperSource.moon && !root.dark
            ? Impulse.phase(root.viewpoint?.y ?? 0, .13, .84) : root.ambient
        dark: root.dark
        statusVisible: root.interactive && !Config.options.lock.minimal
    }
}
