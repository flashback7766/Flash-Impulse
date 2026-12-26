pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "ShaderUrls.js" as Shaders

// A slot is immutable while visible. Qt shares decoded maps between surfaces
// of the same physical resolution, including the small launcher backdrop.
ShaderEffect {
    id: scene
    required property Item controller
    required property string selection

    readonly property var parts: selection.split(":")
    readonly property string family: parts[0].split("-")[0]
    readonly property bool glass: family === "geometry"
    readonly property bool peak: family === "snowmountain"
    readonly property bool planet: family === "earth" || family === "mars"
    property Item terrain: null
    readonly property string base: "file://" + WallpaperSource.libraryDir + "/" + parts[0] + "/"
    readonly property string site: parts[1] || "1"
    readonly property string theme: parts[2] || "dark"
    readonly property string shader: planet ? "planet" : peak ? "mountain" : glass ? "geometry" : "saturn"
    readonly property bool newSky: terrain?.motion?.starSize !== undefined
    readonly property string skyMap: newSky ? "stars.png" : planet ? "sky.jpg" : "stars.jpg"
    readonly property var files: planet
        ? ["world.jpg", "detail.jpg", terrain ? skyMap : "site-" + site + "-" + theme + ".jpg",
           terrain ? "feather-" + site + ".png" : "depth-" + site + ".jpg", "approach-" + site + "-" + theme + ".jpg"]
        : peak ? ["site-" + site + ".jpg", "depth.png", "sky-" + site + ".jpg", "cloud.png"]
        : glass ? [] : ["world.jpg", "ring.png", "rocks.png", skyMap]
    readonly property int resolution: controller.outputExtent * Screen.devicePixelRatio > 1550 ? 4096 : 2560

    component Texture: Image {
        required property int slot
        readonly property string filename: scene.files[slot] ?? ""
        visible: false
        mipmap: true
        asynchronous: true
        retainWhileLoading: true
        sourceSize.width: filename === "world.jpg" && scene.planet
            && scene.controller.outputExtent * Screen.devicePixelRatio > 2800 ? 8192 :
            filename.startsWith("site-") || filename === "depth.png" || filename === "world.jpg"
                || filename === "detail.jpg" ? scene.resolution : -1
        source: filename ? scene.base + filename : ""
        readonly property bool usable: !filename || status === Image.Ready
    }
    Texture { id: first; slot: 0 }
    Texture { id: second; slot: 1 }
    Texture { id: third; slot: 2 }
    Texture { id: fourth; slot: 3 }
    Texture { id: fifth; slot: 4 }
    readonly property bool failed: status === ShaderEffect.Error || first.status === Image.Error
        || second.status === Image.Error || third.status === Image.Error || fourth.status === Image.Error
        || fifth.status === Image.Error || (glass && !bodies)
    readonly property bool ready: !failed && first.usable && second.usable && third.usable
        && fourth.usable && fifth.usable
    readonly property var map1: first
    readonly property var map2: second
    readonly property var map3: third
    readonly property var map4: fourth
    readonly property var map5: fifth

    readonly property vector2d viewport: controller.viewport
    readonly property vector2d pointer: controller.pointer
    readonly property vector2d contact: controller.contact
    readonly property real wave: controller.wave
    readonly property vector4d clockArea: controller.clockArea
    readonly property real clockShade: terrain ? 0 : controller.clockShade
    readonly property real night: theme === "dark" ? 1 : 0
    readonly property real stage: controller.viewpoint?.x ?? 0
    readonly property real ambient: controller.viewpoint?.y ?? 0
    readonly property real accent: family === "earth" ? 1 : peak ? controller.viewpoint?.sky ?? ambient : 0
    readonly property real variant: Number(site)
    readonly property real zoom: controller.moonZoom

    // Keep the last frame in the outgoing slot while switching packs.
    property var shapes: null
    readonly property var bodies: glass ? controller.viewpoint?.bodies ?? shapes : null
    property var pose: !glass && !peak && WallpaperSource.sceneId === selection
        ? controller.viewpoint?.pose ?? shapes : shapes
    Component.onCompleted: shapes = WallpaperSource.tracks?.home2lock[0] ?? null
    function cameraColumn(i: int): vector4d {
        const data = pose
        return data?.length === 24 ? Qt.vector4d(data[i], data[i+1], data[i+2], data[i+3])
            : Qt.vector4d(0, 0, 0, 0)
    }
    readonly property vector4d view0: cameraColumn(0)
    readonly property vector4d view1: cameraColumn(4)
    readonly property vector4d view2: cameraColumn(8)
    readonly property vector4d view3: cameraColumn(12)
    readonly property vector4d view4: cameraColumn(16)
    readonly property vector4d view5: cameraColumn(20)
    readonly property real relief: terrain ? 1 : 0
    readonly property vector4d skyMotion: {
        const track = terrain?.motion
        const yaw = (newSky ? controller.viewpoint?.stars ?? 0
            : track?.sky ? terrain.effectTime * track.sky[2] : 0) * Math.PI / 180
        return Qt.vector4d(track?.sky?.[0] ?? .75, Math.cos(yaw), Math.sin(yaw), track?.starSize ?? 0)
    }
    // The planet has its own rotating frame. Transform the viewing ray
    // back to world space before rotating the independent skybox.
    readonly property vector4d skyAxes: {
        if (!planet || !terrain?.motion.starSize) return Qt.vector4d(1, 0, 1, 0)
        const root = view5.y
        const bank = ((family === "earth" ? 29 : 0) * (1-root) + terrain.motion.tilt * root) * Math.PI / 180
        const pitch = family === "earth" ? 0 : -20 * (1-root) * Math.PI / 180
        return Qt.vector4d(Math.cos(bank), Math.sin(bank), Math.cos(pitch), Math.sin(pitch))
    }
    function skyColumn(i: int): vector3d {
        const m = terrain?.motion?.sphere
        return m ? Qt.vector3d(m[i], m[i+1], m[i+2]) : Qt.vector3d(0, 0, 0)
    }
    readonly property vector3d skyX: skyColumn(0)
    readonly property vector3d skyY: skyColumn(3)
    readonly property vector3d skyZ: skyColumn(6)
    function vector(offset: int): vector4d {
        const key = bodies
        return key ? Qt.vector4d(key[offset], key[offset + 1], key[offset + 2], key[offset + 3])
            : Qt.vector4d(0, 0, 0, 0)
    }
    readonly property vector4d body1: vector(0)
    readonly property vector4d axis1: vector(4)
    readonly property vector4d body2: vector(8)
    readonly property vector4d axis2: vector(12)
    readonly property vector4d body3: vector(16)
    readonly property vector4d axis3: vector(20)
    readonly property vector4d body4: vector(24)
    readonly property vector4d axis4: vector(28)
    readonly property vector4d body5: vector(32)
    readonly property vector4d axis5: vector(36)
    readonly property vector4d body6: vector(40)
    readonly property vector4d axis6: vector(44)

    fragmentShader: Qt.resolvedUrl(Shaders.files[shader])
}
