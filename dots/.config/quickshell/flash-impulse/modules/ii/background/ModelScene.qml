pragma ComponentBehavior: Bound
import QtQuick
import QtQuick3D
import Quickshell
import qs.services
import "ShaderUrls.js" as Shaders

Item {
    id: scene
    required property Item controller
    required property string selection
    required property var motion
    readonly property var parts: selection.split(":")
    readonly property bool glass: motion.kind === "geometry"
    readonly property bool terrain: motion.kind === "earth" || motion.kind === "mars"
    readonly property string base: "file://" + WallpaperSource.libraryDir + "/" + parts[0] + "/"
    readonly property int site: Number(parts[1])
    readonly property bool dark: parts[2] === "dark"
    readonly property bool current: WallpaperSource.sceneId === selection
    readonly property var keys: {
        if (current) {
            const view = controller.viewpoint
            const row = glass ? view?.bodies : view?.pose
            if (row?.length === motion.home2lock[0].length) return row
        }
        return motion.home2lock[0]
    }
    readonly property bool ready: model.ready && (!globe.active || globe.item?.ready === true)
    readonly property bool failed: model.failed || globe.status === Loader.Error || globe.item?.failed === true
    Loader {
        id: globe
        anchors.fill: parent
        active: scene.terrain || !!scene.motion.effect
        // Keep the globe resident behind the terrain. Hiding the loader
        // defers the 4K texture upload until the first departure frame.
        sourceComponent: SuperScene {
            selection: scene.selection
            controller: scene.controller
            terrain: model
            pose: scene.keys
        }
    }
    ModelView {
        id: model
        anchors.fill: parent
        base: scene.base
        motion: scene.motion
        keys: scene.keys
        site: scene.site
        software: Quickshell.env("LIBGL_ALWAYS_SOFTWARE") === "1"
        effectTime: scene.controller.viewpoint?.effectTime ?? 0
        ground: scene.controller.viewpoint?.ground ?? 0
        dustTime: scene.controller.viewpoint?.dustTime ?? 0
        dark: scene.dark
        pointer: scene.controller.pointer
    }
    // The native player keeps the globe behind both layers until the
    // landing ends. The mid layer fades over the terrain independently.
    ShaderEffect {
        anchors.fill: parent
        opacity: scene.terrain && globe.item ? Math.min(1, Math.max(0, scene.keys[16])) : 0
        visible: opacity > 0
        readonly property var chart: globe.item?.map5 ?? null
        readonly property var maskMap: globe.item?.map4 ?? null
        readonly property vector2d viewport: scene.controller.viewport
        readonly property real sizeFactor: scene.terrain ? scene.keys[17] : 1
        readonly property var land: scene.motion.land
        readonly property vector4d pivot: land ? Qt.vector4d(land[0], land[1], land[2],
            2 * model.tangent * height / Math.max(width,height,1)) : Qt.vector4d(0,0,0,0)
        function axis(index: int): vector3d {
            if (!land) return Qt.vector3d(0,0,0)
            const local = Qt.vector3d(land[index], land[index+1], -land[index+2])
            const v = model.incline.times(local)
            return Qt.vector3d(v.x, v.y, -v.z)
        }
        readonly property vector4d quadCentre: {
            const p = axis(3)
            // Use the same site-specific roll as the mesh, including the
            // unrotated shipwreck, or the shoreline turns during touchdown.
            return Qt.vector4d(p.x, p.y, p.z, model.landscapeRoll * Math.PI / 180)
        }
        readonly property vector3d quadU: axis(6)
        readonly property vector3d quadV: axis(9)
        fragmentShader: Qt.resolvedUrl(Shaders.files.approach)
    }
    ShaderEffect {
        anchors.fill: parent
        visible: level > .001
        readonly property vector2d viewport: scene.controller.viewport
        readonly property vector4d area: scene.controller.clockArea
        readonly property real level: scene.controller.clockShade
        fragmentShader: Qt.resolvedUrl(Shaders.files.clockShade)
    }
}
