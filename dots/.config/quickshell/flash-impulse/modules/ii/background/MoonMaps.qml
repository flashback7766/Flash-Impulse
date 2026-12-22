pragma ComponentBehavior: Bound
import QtQuick
import qs.modules.common
import qs.services

// Share decoded images across windows through the Qt image cache. Keep
// only the selected chart at rest. The second slot is for changing sites.
Item {
    id: maps
    visible: false
    required property int resolution
    readonly property int wanted: WallpaperSource.moon ? WallpaperSource.moonSite : 0
    readonly property bool ready: atlas.status === Image.Ready && surface.status === Image.Ready
    readonly property bool failed: atlas.status === Image.Error || surface.status === Image.Error
        || spare.status === Image.Error
    readonly property var site: WallpaperSource.sites[surface.number - 1] ?? null
    readonly property Image globe: atlas
    property bool swapped: false
    readonly property Chart surface: swapped ? second : first
    readonly property Chart spare: swapped ? first : second
    property real blend: 1

    Image {
        id: atlas
        source: maps.wanted ? "file://" + WallpaperSource.moonDir + "/globe.jpg" : ""
        sourceSize: Qt.size(3072, 1536)
        mipmap: true
        asynchronous: true
    }
    component Chart: Image {
        property int number: 0
        source: number ? "file://" + WallpaperSource.moonDir + "/site-" + number + ".jpg" : ""
        sourceSize: Qt.size(maps.resolution, maps.resolution)
        mipmap: true
        asynchronous: true
        retainWhileLoading: true
        onStatusChanged: {
            if (status !== Image.Ready || number !== maps.wanted || this !== maps.spare) return
            const animate = maps.ready && Impulse.motion
            maps.swapped = !maps.swapped
            if (animate) fade.start()
            else maps.spare.number = 0
        }
    }
    Chart { id: first }
    Chart { id: second }

    NumberAnimation {
        id: fade
        target: maps
        property: "blend"
        from: 0
        to: 1
        duration: Impulse.ms(320)
        easing.type: Easing.InOutSine
        onStopped: {
            maps.blend = 1
            maps.spare.number = 0
        }
    }
    function select() {
        fade.stop()
        if (!wanted) surface.number = 0
        spare.number = wanted === surface.number ? 0 : wanted
    }
    onWantedChanged: Qt.callLater(select)
    Component.onCompleted: select()
}
