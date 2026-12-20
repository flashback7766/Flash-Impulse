import qs.modules.common
import QtQuick

Text {
    id: root
    property bool animateChange: false
    property real animationDistanceX: 0
    property real animationDistanceY: 6

    renderType: Text.NativeRendering
    verticalAlignment: Text.AlignVCenter
    property bool shouldUseNumberFont: /^\d+$/.test(root.text)
    property var defaultFont: shouldUseNumberFont ? Appearance.font.family.numbers : Appearance.font.family.main
    
    font {
        hintingPreference: Font.PreferDefaultHinting
        family: defaultFont
        pixelSize: Appearance?.font.pixelSize.small ?? 15
        variableAxes: shouldUseNumberFont ? ({}) : Appearance.font.variableAxes.main
    }
    color: Impulse.ink
    linkColor: Impulse.blue

    // A layout can reposition this label while the text changes. Animate
    // only a local translation and leave the actual anchors and x/y intact.
    transform: Translate {
        x: root.animationDistanceX * root.textOffset
        y: root.animationDistanceY * root.textOffset
    }
    property real textOffset: 0
    Behavior on text {
        enabled: root.animateChange && Impulse.motion && root.visible
        SequentialAnimation {
            ParallelAnimation {
                NumberAnimation { target: root; property: "textOffset"; to: -1; duration: Impulse.ms(80); easing.type: Easing.InQuad }
                NumberAnimation { target: root; property: "opacity"; to: 0; duration: Impulse.ms(80) }
            }
            PropertyAction {}
            PropertyAction { target: root; property: "textOffset"; value: 1 }
            ParallelAnimation {
                ImpulseMove { target: root; property: "textOffset"; to: 0; time: 145 }
                ImpulseMove { target: root; property: "opacity"; to: 1; time: 125 }
            }
        }
    }
}
