pragma ComponentBehavior: Bound

import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts

/**
 * Which permission mode is in force, next to the input where you're about to
 * commit to it. Click or Shift+Tab to cycle.
 *
 * It's always visible rather than tucked into a menu because the gap between
 * "will ask first" and "already ran it" is the one thing you must never have to
 * guess about.
 */
ImpulseButton {
    id: root

    readonly property var info: Ai.permissionModeInfo
    readonly property bool risky: Ai.permissionMode === "yolo"
    readonly property bool planning: Ai.permissionMode === "plan"

    property bool compact: false
    property int size: Impulse.rowHeight
    implicitHeight: size
    Accessible.name: info?.name ?? ""
    implicitWidth: compact ? size : chipRow.implicitWidth + 14
    Behavior on implicitWidth { ImpulseMove { time: 165 } }
    buttonRadius: Impulse.controlRadius

    colBackground: root.risky ? Appearance.colors.colErrorContainer
        : root.planning ? Qt.alpha(Impulse.blue, 0.14)
        : "transparent"
    colBackgroundHover: root.risky ? Appearance.colors.colErrorContainerHover
        : root.planning ? Qt.alpha(Impulse.blue, 0.20)
        : Impulse.raised

    readonly property color foreground: root.risky ? Appearance.colors.colOnErrorContainer
        : root.planning ? Impulse.blue
        : Impulse.ink

    onClicked: Ai.cyclePermissionMode()
    altAction: () => Ai.cyclePermissionMode(true)

    contentItem: RowLayout {
        id: chipRow
        spacing: Impulse.tightGap

        MaterialSymbol {
            Layout.alignment: Qt.AlignCenter
            iconSize: root.compact ? 19 : 17
            color: root.foreground
            text: root.info?.icon ?? "bolt"

            // Yolo gets a pulse: it's the one mode where nothing else will stop a
            // command, and it should never fade into the furniture.
            SequentialAnimation on opacity {
                running: root.risky && Impulse.continuous && root.visible && !!root.Window.window?.visible
                loops: Animation.Infinite
                alwaysRunToEnd: true
                NumberAnimation { from: 1; to: 0.45; duration: 800; easing.type: Easing.InOutSine }
                NumberAnimation { from: 0.45; to: 1; duration: 800; easing.type: Easing.InOutSine }
            }
        }

        ImpulseText {
            visible: !root.compact
            animateChange: true
            Layout.alignment: Qt.AlignVCenter
            font.pixelSize: 13
            weight: 620
            color: root.foreground
            text: root.info?.name ?? ""
        }
    }

    StyledToolTip {
        text: `${root.info?.name ?? ""}\n${root.info?.hint ?? ""}\n${Translation.tr("Shift+Tab to cycle")}`
    }
}
