pragma ComponentBehavior: Bound
import QtQuick

// Transform the whole captured scene, including OCR and the blur mask.
// Relaying zoom into each paragraph would relayout text on every frame.
Item {
    id: root
    clip: true
    property real zoom: 1
    property real offsetX: 0
    property real offsetY: 0
    default property alias contents: scene.data
    readonly property bool changed: Math.abs(zoom - 1) > 0.001 || Math.abs(offsetX) > 0.5 || Math.abs(offsetY) > 0.5

    function reset() {
        zoom = 1
        offsetX = offsetY = 0
    }

    function place(x, y, anchorX, anchorY, factor) {
        zoom = Math.max(0.1, Math.min(5, factor))
        offsetX = x - anchorX * zoom
        offsetY = y - anchorY * zoom
    }

    data: [
        Item {
            id: scene
            width: root.width
            height: root.height
            x: root.offsetX
            y: root.offsetY
            scale: root.zoom
            transformOrigin: Item.TopLeft
        },
        PinchHandler {
            id: pinch
            target: null
            rotationAxis.enabled: false
            property real startZoom
            property real anchorX
            property real anchorY
            onActiveChanged: {
                if (!active) return
                startZoom = root.zoom / (activeScale || 1)
                anchorX = (centroid.position.x - root.offsetX) / root.zoom
                anchorY = (centroid.position.y - root.offsetY) / root.zoom
            }
            function update() {
                if (!active || activeScale <= 0) return
                const raw = startZoom * activeScale
                root.place(centroid.position.x, centroid.position.y, anchorX, anchorY, raw)
                if (root.zoom !== raw) startZoom = root.zoom / activeScale
            }
            onScaleChanged: update()
            onTranslationChanged: update()
        },
        DragHandler {
            target: null
            maximumPointCount: 1
            cursorShape: active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            property real startX
            property real startY
            onActiveChanged: if (active) {
                startX = root.offsetX
                startY = root.offsetY
            }
            onTranslationChanged: {
                if (!active || pinch.active) return
                root.offsetX = startX + activeTranslation.x
                root.offsetY = startY + activeTranslation.y
            }
        },
        WheelHandler {
            target: null
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                const a = event.angleDelta
                const p = event.pixelDelta
                const precise = (p.x || p.y) && !(a.y && a.y % 120 === 0)
                const d = precise ? p : a
                if (!d.y || Math.abs(d.x) > Math.abs(d.y) || pinch.active) {
                    event.accepted = false
                    return
                }
                const next = root.zoom * Math.pow(1.12, d.y / (precise ? 60 : 120))
                root.place(event.x, event.y, (event.x - root.offsetX) / root.zoom,
                    (event.y - root.offsetY) / root.zoom, next)
                event.accepted = true
            }
        },
        TapHandler { onDoubleTapped: root.reset() }
    ]
}
