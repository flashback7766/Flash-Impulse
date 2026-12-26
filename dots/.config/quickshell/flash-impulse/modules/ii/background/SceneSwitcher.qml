pragma ComponentBehavior: Bound
import QtQuick
import qs.modules.common
import qs.services

// The earlier slot remains fully opaque until the new textures have loaded
// and faded over it. Release it completely when the animation stops.
Item {
    id: switcher
    required property Item controller
    readonly property string wanted: WallpaperSource.sceneId
    readonly property bool resolved: WallpaperSource.motionReady
    property Loader current: null
    readonly property Loader spare: current === one ? two : one
    readonly property bool ready: !!current && !current.item?.failed
    readonly property bool failed: current?.item?.failed === true
        || (!!wanted && spare.key === wanted && spare.item?.failed === true)

    component Slot: Loader {
        id: slot
        anchors.fill: parent
        property string key: ""
        active: !!key
        readonly property bool loaded: !!item?.ready
        visible: slot === switcher.current || fade.running && !!key && loaded
        z: slot === switcher.current ? 1 : 0
        opacity: slot === switcher.current ? switcher.level : 1
        sourceComponent: SceneSlot {
            controller: switcher.controller
            selection: slot.key
        }
        onLoadedChanged: if (loaded) Qt.callLater(switcher.showReady)
    }
    Slot { id: one }
    Slot { id: two }

    property real level: 1
    NumberAnimation {
        id: fade
        target: switcher
        property: "level"
        from: 0
        to: 1
        duration: Impulse.ms(380)
        easing.type: Easing.InOutSine
        onStopped: {
            switcher.level = 1
            switcher.spare.key = ""
        }
    }
    function showReady() {
        if (!wanted || !spare.loaded || spare.key !== wanted) return
        const animate = !!current && Impulse.motion
        current = spare
        if (animate) fade.start()
        else spare.key = ""
    }
    function select() {
        if (wanted && !resolved) return
        fade.stop()
        spare.key = ""
        if (!wanted) {
            if (current) current.key = ""
            current = null
            return
        }
        if (current?.key !== wanted) {
            spare.key = wanted
            showReady()
        }
    }
    onWantedChanged: Qt.callLater(select)
    onResolvedChanged: if (resolved) Qt.callLater(select)
    Component.onCompleted: select()
}
