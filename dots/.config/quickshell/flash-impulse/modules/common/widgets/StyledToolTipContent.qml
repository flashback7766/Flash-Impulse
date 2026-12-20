import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root
    required property string text
    property bool shown: false
    property real horizontalPadding: Impulse.controlInset
    property real verticalPadding: Impulse.iconGap
    property alias font: tooltipTextObject.font
    implicitWidth: Math.min(360, tooltipTextObject.implicitWidth) + 2 * root.horizontalPadding
    implicitHeight: tooltipTextObject.implicitHeight + 2 * root.verticalPadding

    property bool isVisible: backgroundRectangle.opacity > 0

    Rectangle {
        id: backgroundRectangle
        anchors {
            bottom: root.bottom
            horizontalCenter: root.horizontalCenter
        }
        color: Appearance?.colors.colTooltip ?? "#3C4043"
        radius: Impulse.controlRadius
        opacity: shown ? 1 : 0
        width: root.implicitWidth
        height: root.implicitHeight
        transform: Translate {
            y: (1 - backgroundRectangle.opacity) * 3
        }
        Behavior on opacity { ImpulseMove { time: 130 } }

        StyledText {
            id: tooltipTextObject
            anchors.centerIn: parent
            width: Math.min(360, implicitWidth)
            text: root.text
            font.pixelSize: Appearance?.font.pixelSize.smaller ?? 14
            font.hintingPreference: Font.PreferNoHinting // Prevent shaky text
            color: Appearance?.colors.colOnTooltip ?? "#FFFFFF"
            wrapMode: Text.Wrap
        }
    }   
}

