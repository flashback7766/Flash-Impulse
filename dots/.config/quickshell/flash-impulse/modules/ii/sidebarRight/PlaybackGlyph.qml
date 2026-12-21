pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.modules.common
import qs.modules.common.widgets

// The two halves of the triangle separate into the pause bars.
Shape {
    id: root
    required property bool playing
    property color ink: Impulse.accent
    property real phase: playing ? 1 : 0
    width: 22
    height: 22
    preferredRendererType: Shape.CurveRenderer
    Behavior on phase { ImpulseMove { time: 275 } }
    ShapePath {
        strokeWidth: -1
        fillColor: root.ink
        startX: 5
        startY: 3
        PathLine { x: 12 - 3 * root.phase; y: 7 - 4 * root.phase }
        PathLine { x: 12 - 3 * root.phase; y: 15 + 4 * root.phase }
        PathLine { x: 5; y: 19 }
        PathLine { x: 5; y: 3 }
    }
    ShapePath {
        strokeWidth: -1
        fillColor: root.ink
        startX: 11.75 + 1.25 * root.phase
        startY: 6.86 - 3.86 * root.phase
        PathLine { x: 19 - 2 * root.phase; y: 11 - 8 * root.phase }
        PathLine { x: 19 - 2 * root.phase; y: 11 + 8 * root.phase }
        PathLine { x: 11.75 + 1.25 * root.phase; y: 15.14 + 3.86 * root.phase }
        PathLine { x: 11.75 + 1.25 * root.phase; y: 6.86 - 3.86 * root.phase }
    }
}
