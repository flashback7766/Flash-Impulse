import QtQuick
import QtQuick.Shapes
import qs.modules.common

Shape {
    id: mark
    property color ink: Impulse.accent
    implicitWidth: 22
    implicitHeight: 22
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
        strokeWidth: -1
        fillColor: mark.ink
        Behavior on fillColor { ColorAnimation { duration: Impulse.ms(140) } }
        PathSvg { path: "M6 1 H22 L19 5 H10 L8 9 H17 L4 22 L7 13 L1 13 Z" }
    }
}
