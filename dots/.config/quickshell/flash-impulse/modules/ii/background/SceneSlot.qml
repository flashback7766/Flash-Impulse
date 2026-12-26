pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// Keep the legacy shader available for older local imports, including
// installations where the optional Quick 3D module is not yet installed.
Loader {
    id: slot
    required property Item controller
    required property string selection
    readonly property string packKey: selection.split(":")[0]
    readonly property string family: packKey.split("-")[0]
    property var motion: null
    property bool fallback: false
    readonly property bool ready: status === Loader.Ready && item?.ready === true
    readonly property bool failed: (fallback && status === Loader.Error) || item?.failed === true

    function open() {
        if (!selection) return
        motion = WallpaperSource.tracks
        const models = !fallback && motion?.format === 2 && motion.kind === family
            && (family === "geometry" || family === "snowmountain" || !!motion.land || !!motion.effect)
        const args = { controller, selection }
        if (models) args.motion = motion
        setSource(Qt.resolvedUrl(models ? "ModelScene.qml" : "SuperScene.qml"), args)
    }
    onStatusChanged: if (status === Loader.Error && !fallback) {
        fallback = true
        Qt.callLater(open)
    }
    Component.onCompleted: open()
}
