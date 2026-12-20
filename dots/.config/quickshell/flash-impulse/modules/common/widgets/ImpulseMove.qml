import QtQuick
import qs.modules.common

NumberAnimation {
    property int time: 205
    duration: Impulse.ms(time)
    easing.type: Easing.InOutQuad
}
