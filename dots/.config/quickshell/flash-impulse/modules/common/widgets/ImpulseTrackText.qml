pragma ComponentBehavior: Bound
import QtQuick
import qs.modules.common

// Two lines share a fixed baseline and a clipped viewport. A rapid second
// change keeps the more visible title and retires the other one.
Item {
    id: root
    required property string text
    property int size: 14
    property int weight: 600
    property color color: Impulse.ink
    property real distance: height
    property int duration: 300
    property int alignment: Text.AlignLeft
    property int minimumSize: size
    property bool numeric: false
    property real blend: 1
    property bool ready: false
    implicitHeight: current.implicitHeight
    implicitWidth: current.implicitWidth
    clip: true
    Component.onCompleted: {
        current.text = text
        ready = true
    }
    onTextChanged: {
        if (!ready) return
        if (blend >= 0.5) previous.text = current.text
        current.text = text
        if (visible && previous.text && text && Impulse.motion) swap.restart()
        else {
            swap.stop()
            blend = 1
        }
    }
    ImpulseMove { id: swap; target: root; property: "blend"; from: 0; to: 1; time: root.duration }
    ImpulseText {
        id: previous
        visible: root.blend < 1
        width: parent.width
        y: -root.blend * root.distance
        opacity: 1 - root.blend
        font.pixelSize: root.size
        horizontalAlignment: root.alignment
        verticalAlignment: Text.AlignVCenter
        fontSizeMode: root.minimumSize < root.size ? Text.HorizontalFit : Text.FixedSize
        minimumPixelSize: root.minimumSize
        font.features: root.numeric ? ({"tnum": 1}) : ({})
        weight: root.weight
        color: root.color
    }
    ImpulseText {
        id: current
        width: parent.width
        y: (1 - root.blend) * root.distance
        opacity: root.blend
        font.pixelSize: root.size
        horizontalAlignment: root.alignment
        verticalAlignment: Text.AlignVCenter
        fontSizeMode: root.minimumSize < root.size ? Text.HorizontalFit : Text.FixedSize
        minimumPixelSize: root.minimumSize
        font.features: root.numeric ? ({"tnum": 1}) : ({})
        weight: root.weight
        color: root.color
    }
}
