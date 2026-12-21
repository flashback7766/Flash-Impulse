pragma ComponentBehavior: Bound
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick

ImpulseButton {
    id: root
    required property var target
    readonly property bool shown: !target.following && !target.atYEnd && target.contentHeight > target.height
    anchors.bottom: parent.bottom
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottomMargin: Impulse.controlInset
    visible: shown || opacity > 0
    enabled: shown
    opacity: shown ? 1 : 0
    transform: Translate { y: 8 * (1 - root.opacity) }
    Behavior on opacity { ImpulseMove { time: root.shown ? 170 : 120 } }
    implicitWidth: Impulse.touchHeight
    implicitHeight: Impulse.touchHeight
    buttonRadius: Impulse.panelRadius
    colBackground: Impulse.warm
    colBackgroundHover: Qt.lighter(Impulse.warm, 1.1)
    Accessible.name: Translation.tr("Scroll to Bottom")
    onClicked: target.returnToEnd()
    contentItem: MaterialSymbol {
        text: "arrow_downward"
        iconSize: 23
        color: Impulse.warmInk
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        transform: Translate {
            y: root.hovered ? 2 : 0
            Behavior on y { ImpulseMove { time: 150 } }
        }
    }
    StyledToolTip { text: root.Accessible.name }
}
