import QtQuick
import qs.modules.common

// Two inexpensive overlays, independent of delegate recycling. Never render
// the entire scroll view to a texture or intercept input over its edges.
Item {
    id: root
    required property Flickable target
    property bool vertical: true
    property color color: Appearance.colors.colLayer1Base
    property real fadeSize: vertical ? 30 : 22
    readonly property real extent: vertical ? height : width
    readonly property real depth: Math.min(fadeSize, Math.floor(extent * 0.18))
    readonly property bool overflowing: extent > 0 && (vertical
        ? target.contentHeight + target.topMargin + target.bottomMargin
        : target.contentWidth + target.leftMargin + target.rightMargin) > extent + 1

    parent: target
    width: target.width
    height: target.height
    x: parent === target ? 0 : target.x
    y: parent === target ? 0 : target.y
    enabled: false
    z: 9

    EndGradient {
        anchors.top: parent.top
        anchors.left: parent.left
        shown: root.overflowing && !(root.vertical ? root.target.atYBeginning : root.target.atXBeginning)
    }
    EndGradient {
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        shown: root.overflowing && !(root.vertical ? root.target.atYEnd : root.target.atXEnd)
        rotation: 180
    }

    component EndGradient: Rectangle {
        required property bool shown
        height: root.vertical ? root.depth : parent.height
        width: root.vertical ? parent.width : root.depth
        visible: opacity > 0
        opacity: shown ? 1 : 0
        Behavior on opacity {
            NumberAnimation { duration: Impulse.ms(145); easing.type: Easing.OutCubic }
        }
        gradient: Gradient {
            orientation: root.vertical ? Gradient.Vertical : Gradient.Horizontal
            GradientStop { position: 0; color: Qt.alpha(root.color, 0.97) }
            GradientStop { position: 0.24; color: Qt.alpha(root.color, 0.78) }
            GradientStop { position: 0.55; color: Qt.alpha(root.color, 0.34) }
            GradientStop { position: 0.82; color: Qt.alpha(root.color, 0.07) }
            GradientStop { position: 1; color: Qt.alpha(root.color, 0) }
        }
    }
}
