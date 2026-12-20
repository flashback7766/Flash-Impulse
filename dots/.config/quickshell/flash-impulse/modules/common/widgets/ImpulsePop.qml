import QtQuick
import qs.modules.common

// A separate transform so hover feedback does not replace a button's press scale.
Scale {
    id: pop
    required property Item item
    property bool hovered: false
    property real strength: 0.08
    property real hoverScale: 1.06
    property real lift: hovered ? hoverScale : 1
    property real pulse: 0
    origin.x: item.width / 2
    origin.y: item.height / 2
    xScale: lift + pulse * strength
    yScale: xScale
    Behavior on lift { ImpulseMove { time: 165 } }
    function play() {
        if (Impulse.motion && item.visible) bounce.restart()
    }
    property SequentialAnimation bounce: SequentialAnimation {
        ImpulseMove { target: pop; property: "pulse"; to: 1; time: 95 }
        ImpulseMove { target: pop; property: "pulse"; to: 0; time: 240; easing.type: Easing.OutBack }
    }
}
