pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.modules.common
import qs.services
import "MoonMotion.js" as Moon

// A static scene until an input or session transition changes a uniform.
// Cache the result so a music widget doesn't repaint the shader on every frame.
ShaderEffect {
    id: root
    property real lockProgress: 0
    property real ambient: 0
    // Use the existing desktop reveal clock. The secure surface and the
    // desktop agree on a zero-strength reflection at both endpoints.
    property real reveal: 0
    property bool interactive: true
    property real framing: 1
    property real night: WallpaperSource.darkOrbit ? 1 : 0
    property vector2d viewport: Qt.vector2d(width, height)
    property vector2d pointer: Qt.vector2d(depthX, depthY)
    // Before the surface is configured its zero-sized center would look
    // like the top left, pulling the scene diagonally on the first frame.
    readonly property bool tracking: width > 0 && height > 0 && visible && interactive
        && ambient < 0.01 && Impulse.continuous
    property point aim: Qt.point(width / 2, height / 2)
    property real depthX: tracking ? 2 * aim.x / Math.max(1, width) - 1 : 0
    property real depthY: tracking ? 2 * aim.y / Math.max(1, height) - 1 : 0
    Behavior on depthX { NumberAnimation { duration: Impulse.ms(330); easing.type: Easing.OutCubic } }
    Behavior on depthY { NumberAnimation { duration: Impulse.ms(330); easing.type: Easing.OutCubic } }

    // One soft wave, only when tapping empty space. No frame timer at rest.
    property real wave: 1
    property vector2d contact: Qt.vector2d(0.5, 0.5)
    function ripple(x, y) {
        if (!tracking || !width || !height || wave < 0.45) return
        contact = Qt.vector2d(x / width, y / height)
        rippleMotion.restart()
    }
    NumberAnimation {
        id: rippleMotion
        target: root
        property: "wave"
        from: 0
        to: 1
        duration: Impulse.ms(880)
    }
    onTrackingChanged: if (!tracking && rippleMotion.running) {
        rippleMotion.stop()
        wave = 1
    }
    layer.enabled: true
    layer.smooth: true

    property real outputExtent: Math.max(width, height)
    MoonMaps {
        id: maps
        resolution: root.outputExtent * Screen.devicePixelRatio > 2560 ? 4096 : 2560
    }
    property var globe: maps.globe
    property var terrain: maps.surface
    property var previous: maps.blend < 1 ? maps.spare : maps.surface
    readonly property real siteMix: maps.blend
    readonly property bool lunar: WallpaperSource.moon && maps.ready && !!maps.site
    readonly property bool loadingMoon: WallpaperSource.moon && !lunar && !maps.failed
    property var viewpoint: GlobalStates.moonCamera
    property real softness: 0
    property vector4d clockArea: Qt.vector4d(0, 0, 0, 0)
    property real clockShade: 0
    readonly property real moonZoom: Math.max(1, Math.min(2, Config.options.background.parallax.workspaceZoom))
    readonly property var homeView: Moon.desktop(maps.surface.number)
    readonly property var scene: lunar && viewpoint?.x > 0 ? viewpoint : homeView
    readonly property real altitude: scene.x
    readonly property real distant: scene.y
    readonly property vector4d attitude: scene.spin
    readonly property vector4d illumination: scene.sun
    readonly property vector3d planet: Qt.vector3d(scene.center.x, -scene.center.y, scene.eye + scene.center.z)
    readonly property real focal: .5 / Math.tan(scene.fov * Math.PI / 360)
    readonly property real homeDepth: homeView.eye + homeView.center.z

    // A crossfade keeps both projections. Reusing the incoming site's
    // coordinates would visibly spin the old chart on the first frame.
    readonly property var oldSite: WallpaperSource.sites[previous.number - 1]
    readonly property var oldView: Moon.desktop(previous.number)
    readonly property vector4d oldAttitude: oldView.spin
    readonly property vector4d oldPlanet: Qt.vector4d(oldView.center.x, -oldView.center.y,
        oldView.eye + oldView.center.z, oldSite?.span ?? 1)
    readonly property vector3d oldEast: axis(oldSite, 0)
    readonly property vector3d oldCenter: axis(oldSite, 2)

    Image {
        id: spacecraft
        visible: false
        asynchronous: true
        mipmap: true
        source: root.lunar && root.scene.craft && WallpaperSource.hasSatellite
            ? "file://" + WallpaperSource.moonDir + "/satellite.png" : ""
    }
    property var satellite: spacecraft.status === Image.Ready ? spacecraft : maps.globe
    readonly property vector4d orbiting: {
        const c = scene.craft
        return c && spacecraft.status === Image.Ready
            ? Qt.vector4d(c.pos.x, -c.pos.y, c.pos.z, c.scale) : Qt.vector4d(0, 0, 0, 0)
    }
    readonly property real tile: scene.craft?.tile ?? 0
    readonly property real siteSpan: maps.site?.span ?? 1
    function axis(site: var, index: int): vector3d {
        const v = site?.basis[index]
        return v ? Qt.vector3d(v[0], v[1], v[2]) : Qt.vector3d(0, 0, 0)
    }
    readonly property vector3d siteEast: axis(maps.site, 0)
    readonly property vector3d siteSouth: axis(maps.site, 1)
    readonly property vector3d siteCenter: axis(maps.site, 2)

    fragmentShader: Qt.resolvedUrl(lunar ? "moon.frag.qsb" : "orbit.frag.qsb")
}
