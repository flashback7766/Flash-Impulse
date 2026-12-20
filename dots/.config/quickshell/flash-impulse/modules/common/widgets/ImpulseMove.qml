import QtQuick
import qs.modules.common

NumberAnimation {
    property int time: 240
    duration: Impulse.ms(time)
    easing.type: Easing.OutCubic
}
