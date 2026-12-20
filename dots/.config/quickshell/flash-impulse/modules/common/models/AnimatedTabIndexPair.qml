import QtQuick
import qs.modules.common

// idx1 is the "leading" indicator position, idx2 is the "following" one
// The former animates faster than the latter, see the NumberAnimations below
QtObject {
    id: root
    required property real index

    property real idx1: index
    property real idx2: index
    property int idx1Duration: 100
    property int idx2Duration: 300

    Behavior on idx1 {
        NumberAnimation {
            duration: Impulse.ms(root.idx1Duration)
            easing.type: Easing.OutSine
        }
    }
    Behavior on idx2 {
        NumberAnimation {
            duration: Impulse.ms(root.idx2Duration)
            easing.type: Easing.OutSine
        }
    }
}
