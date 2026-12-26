pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.modules.common
import qs.modules.common.widgets

ImpulseButton {
    id: choice
    required property string label
    required property string preview
    property bool compact: false
    property bool automatic: false
    Layout.fillWidth: true
    Layout.preferredWidth: 1
    Layout.preferredHeight: compact ? Math.round(Math.max(72, Math.min(108, width * .64)))
        : Math.round(Math.max(90, Math.min(128, width * .61)))
    Accessible.name: label
    Accessible.role: Accessible.RadioButton
    Accessible.checked: toggled
    ClippingRectangle {
        anchors.fill: parent
        anchors.margins: 3
        radius: Impulse.smallRadius
        color: Impulse.field
        Image {
            anchors.fill: parent
            fillMode: Image.PreserveAspectCrop
            source: choice.preview
            sourceSize.width: 410
            asynchronous: true
            retainWhileLoading: true
            scale: choice.down ? 1 : choice.hovered ? 1.055 : 1.01
            Behavior on scale { ImpulseMove { time: 240 } }
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.18; color: "transparent" }
                GradientStop { position: 1; color: "#e60b0d12" }
            }
        }
        MaterialSymbol {
            anchors { left: parent.left; top: parent.top; margins: 7 }
            visible: choice.automatic
            text: "schedule"
            iconSize: 19
            color: "white"
        }
        ImpulseText {
            id: caption
            anchors { bottom: parent.bottom; left: parent.left; right: parent.right; margins: 7 }
            text: choice.label
            color: "white"
            horizontalAlignment: choice.compact ? Text.AlignHCenter : Text.AlignLeft
            weight: 640
            font.pixelSize: choice.compact ? 12 : 14
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 11
        }
        Rectangle {
            anchors { right: parent.right; top: parent.top; margins: Impulse.iconGap }
            width: 20
            height: width
            radius: width / 2
            color: Impulse.warm
            opacity: choice.toggled ? 1 : 0
            scale: 0.72 + 0.28 * opacity
            Behavior on opacity { ImpulseMove { time: 180 } }
            MaterialSymbol { anchors.centerIn: parent; text: "check"; iconSize: 16; color: Impulse.warmInk }
        }
    }
    Rectangle {
        anchors.fill: parent
        color: "transparent"
        radius: Impulse.controlRadius
        border.color: Impulse.accent
        border.width: 2
        opacity: choice.toggled ? 1 : 0
        Behavior on opacity { ImpulseMove { time: 165 } }
    }
    StyledToolTip { text: choice.label; visible: choice.hovered && caption.truncated }
}
