pragma ComponentBehavior: Bound
import QtQuick
import QtQuick3D

// Also loaded by the offline gallery renderer, without a Quickshell session.
Item {
    id: view
    required property string base
    required property var motion
    required property var keys
    required property int site
    required property bool dark
    property bool software: false
    property real effectTime: 0
    property real dustTime: 0
    property real ground: 0
    readonly property quaternion incline: {
        const axis = motion.ground
        if (!axis || ground <= 0) return Qt.quaternion(1, 0, 0, 0)
        const half = axis[3] * ground * Math.PI / 360
        const s = Math.sin(half)
        return Qt.quaternion(Math.cos(half), axis[0]*s, axis[1]*s, axis[2]*s)
    }
    property vector2d pointer: Qt.vector2d(0, 0)
    readonly property bool ready: content.status === Loader.Ready && content.item?.ready !== false
    readonly property bool failed: content.status === Loader.Error || content.item?.failed === true
    // The shipwreck has a horizontal shoreline in the source camera.
    // Keep that horizon on wide displays and fit the mesh without rolling it.
    readonly property bool shipwreck: motion.kind === "earth" && site === 4
    readonly property real roll: shipwreck ? 0 : Math.max(0, Math.min(1, (width / Math.max(height, 1) - .71) / .62))
    readonly property real lens: motion.fov
    readonly property bool ridge: motion.kind === "earth" && site === 5
    readonly property real landscapeRoll: roll * (ridge ? -90 : 90)
    readonly property real tangent: {
        // Half-extents in the original portrait camera's projection.
        // Measured from the intersection of the terrain silhouettes for
        // the complete landing pitch and all four pointer extremes. The
        // two editions of each planet share the same mesh boundaries.
        const bounds = motion.kind === "earth"
            ? [[.78,1.01], [1.20,.95], [1.26,1.23], [.90,1.01], [.60,.94]]
            : [[1.36,1.32], [.97,1.01], [1,1.01], [1.04,1.01], [.60,.81]]
        const extent = bounds[site - 1] ?? [1,1]
        const side = Math.max(1, width, height)
        const x = width / side, y = height / side
        const angle = roll * Math.PI / 2, c = Math.cos(angle), s = Math.sin(angle)
        const fit = Math.min(1, 1.6 * Math.min(x, y),
            extent[0] / Math.max(.01, c*x + s*y),
            extent[1] / Math.max(.01, s*x + c*y))
        return Math.tan(lens * Math.PI / 360) * fit
    }

    function triple(index: int): vector3d {
        return Qt.vector3d(keys[index], keys[index + 1], keys[index + 2])
    }
    function vector(index: int): vector4d {
        return Qt.vector4d(keys[index], keys[index + 1], keys[index + 2], keys[index + 3])
    }
    Loader {
        id: content
        anchors.fill: parent
        sourceComponent: view.motion.kind === "geometry" ? discs
            : view.motion.kind === "snowmountain" ? mountain : view.motion.effect ? rocks : terrain
    }
    Component {
        id: discs
        GlassScene { shot: view }
    }
    Component {
        id: mountain
        SummitScene { shot: view }
    }
    Component {
        id: terrain
        LandingScene { shot: view }
    }
    Component {
        id: rocks
        RingScene { shot: view }
    }
}
