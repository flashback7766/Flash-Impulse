import QtQuick
import qs.modules.common

NumberAnimation {
    property int time: 240
    duration: Impulse.ms(time)
    easing.type: Easing.BezierSpline
    easing.bezierCurve: [0.22, 0.68, 0.22, 1, 1, 1]
}
