import QtQuick
import QtQuick.Shapes
import Quickshell
import qs.modules.common

Item {
    id: root
    
    property real sides: 12  
    property int implicitSize: 100
    property real amplitude: implicitSize / 50
    property int renderPoints: 360
    property color color: "#605790"
    property alias strokeWidth: shapePath.strokeWidth
    property bool constantlyRotate: false

    implicitWidth: implicitSize
    implicitHeight: implicitSize

    property real shapeRotation: 0

    // Rotate the cached shape at 3 radians of phase per second. Rebuilding
    // all 360 vertices once per frame scales badly on fast displays.
    NumberAnimation on shapeRotation {
        running: root.constantlyRotate && root.visible && Impulse.continuous
        from: 0
        to: 2 * Math.PI
        duration: 2094
        loops: Animation.Infinite
    }

    Behavior on sides {
        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
    }

    Shape {
        id: shape
        anchors.fill: parent
        rotation: root.constantlyRotate ? -root.shapeRotation * 180 / (Math.PI * Math.max(1, root.sides)) : 0
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            id: shapePath
            strokeWidth: 0
            fillColor: root.color
            pathHints: ShapePath.PathSolid & ShapePath.PathNonIntersecting

            PathPolyline {
                property var pointsList: {
                    var points = []
                    var cx = shape.width / 2   // center x
                    var cy = shape.height / 2  // center y
                    var steps = root.renderPoints
                    var radius = root.implicitSize / 2 - root.amplitude
                    for (var i = 0; i <= steps; i++) {
                        var angle = (i / steps) * 2 * Math.PI
                        var rotatedAngle = angle * root.sides + Math.PI/2
                        var wave = Math.sin(rotatedAngle) * root.amplitude
                        var x = Math.cos(angle) * (radius + wave) + cx
                        var y = Math.sin(angle) * (radius + wave) + cy
                        points.push(Qt.point(x, y))
                    }
                    return points
                }

                path: pointsList
            }
            
        }
    }
}
