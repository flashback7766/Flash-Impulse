pragma ComponentBehavior: Bound
import QtQuick
import qs.modules.common
import qs.services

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
    fragmentShader: Qt.resolvedUrl("orbit.frag.qsb")
}
