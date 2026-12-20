import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Controls

/**
 * A ListView with animations.
 */
ListView {
    id: root
    property color edgeColor: Appearance.colors.colLayer1Base
    property bool fadeEdges: true
    ScrollEdgeFade { target: root; color: root.edgeColor; visible: root.fadeEdges && root.interactive }
    spacing: Impulse.iconGap
    property real removeOvershoot: 20 // Account for gaps and bouncy animations
    property int dragIndex: -1
    property real dragDistance: 0
    function resetDrag() {
        dragIndex = -1
        dragDistance = 0
    }
    property bool popin: true
    property bool animateAppearance: true
    property bool animateMovement: false
    maximumFlickVelocity: 3500
    boundsBehavior: Flickable.DragOverBounds
    ScrollBar.vertical: StyledScrollBar {}
    ScrollInput { view: root }

    add: Transition {
        enabled: root.animateAppearance && Impulse.motion
        ImpulseMove { property: "opacity"; from: 0; to: 1; time: 155 }
        ImpulseMove { property: "scale"; from: root.popin ? 0.975 : 1; to: 1; time: 195 }
    }
    displaced: Transition {
        enabled: (root.animateMovement || root.animateAppearance) && Impulse.motion
        ImpulseMove { property: "y"; time: 205 }
        ImpulseMove { properties: "opacity,scale"; to: 1; time: 125 }
    }
    move: Transition {
        enabled: root.animateMovement && Impulse.motion
        ImpulseMove { property: "y"; time: 205 }
    }
    remove: Transition {
        enabled: root.animateAppearance && Impulse.motion
        ImpulseMove { property: "opacity"; to: 0; time: 125 }
        ImpulseMove { property: "scale"; to: root.popin ? 0.975 : 1; time: 135 }
    }
}
