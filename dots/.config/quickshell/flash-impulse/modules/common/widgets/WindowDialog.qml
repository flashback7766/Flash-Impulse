import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.modules.common
import qs.modules.common.widgets

Rectangle {
    id: root
    property bool show: false
    default property alias contentData: contentColumn.data
    property real backgroundHeight: contentColumn.implicitHeight + inset * 2
    property real backgroundWidth: 350
    readonly property real inset: Impulse.cardInset
    property bool constrained: false
    implicitWidth: backgroundWidth
    implicitHeight: backgroundHeight
    signal dismiss()
    Keys.onEscapePressed: event => {
        root.dismiss()
        event.accepted = true
    }

    // Size once, then fade and translate as a unit. Reflow during opening
    // used to move the buttons under the pointer and clip the bottom row.
    property real progress: show ? 1 : 0
    Behavior on progress { ImpulseMove { time: root.show ? 225 : 145 } }
    visible: show || progress > 0
    opacity: progress
    color: constrained ? Appearance.colors.colScrim : "transparent"
    radius: Appearance.rounding.screenRounding - Appearance.sizes.hyprlandGapsOut + 1

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        hoverEnabled: true
        onWheel: event => event.accepted = true
        onClicked: root.dismiss()
    }

    Rectangle {
        id: dialogBackground
        anchors.centerIn: parent
        width: Math.min(root.backgroundWidth, Math.max(0, root.width - (root.constrained ? 2 * root.inset : 0)))
        height: Math.min(root.backgroundHeight, Math.max(0, root.height - (root.constrained ? 2 * root.inset : 0)))
        transform: Translate { y: Math.round((1 - root.progress) * 12) }
        radius: Impulse.panelRadius
        color: Appearance.colors.colLayer3Base
        border.color: Impulse.line
        border.width: 1
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            hoverEnabled: true
        }
        Flickable {
            id: viewport
            anchors.fill: parent
            anchors.margins: root.inset
            enabled: root.show
            contentWidth: width
            contentHeight: Math.max(height, root.backgroundHeight - 2 * root.inset)
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds
            clip: interactive
            ScrollEdgeFade { target: viewport; color: dialogBackground.color }
            ColumnLayout {
                id: contentColumn
                width: viewport.width
                height: viewport.contentHeight
                spacing: Impulse.sectionGap
            }
        }
    }
}
