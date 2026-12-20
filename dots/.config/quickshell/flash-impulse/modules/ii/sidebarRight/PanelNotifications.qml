pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets

ColumnLayout {
    id: root
    required property bool compact
    property real entrance: 1
    property bool expanded: false
    property real feedHeight: folded ? 73 : compact ? 310 : 160
    Behavior on feedHeight { enabled: root.entrance > 0; ImpulseMove { time: 315; easing.type: Easing.InOutCubic } }
    readonly property bool folded: compact && !expanded
    readonly property int extra: Math.max(0, Notifications.appNameList.length - 1)
    spacing: Impulse.iconGap
    Layout.minimumHeight: implicitHeight

    onEntranceChanged: if (entrance === 0) expanded = false
    onFoldedChanged: if (folded) feed.positionViewAtBeginning()

    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: 4
        spacing: Impulse.gap
        ImpulseText {
            text: Translation.tr("Notifications")
            font.pixelSize: 17
            weight: 670
        }
        Rectangle {
            implicitWidth: Math.max(21, countLabel.implicitWidth + 10)
            implicitHeight: 21
            radius: Impulse.smallRadius
            color: Impulse.surface
            ImpulseText {
                id: countLabel
                anchors.centerIn: parent
                text: Notifications.list.length
                font.pixelSize: 12
                weight: 650
            }
        }
        Item { Layout.fillWidth: true }
        PanelAction {
            implicitWidth: 32
            implicitHeight: Impulse.compactHeight
            colBackground: "transparent"
            symbol: Notifications.silent ? "notifications_paused" : "notifications"
            hint: Translation.tr("Do not disturb")
            toggled: Notifications.silent
            onClicked: Notifications.silent = !Notifications.silent
        }
        ImpulseButton {
            implicitWidth: clearText.implicitWidth + 10
            implicitHeight: Impulse.compactHeight
            buttonRadius: Impulse.controlRadius
            enabled: Notifications.list.length > 0
            onClicked: Notifications.discardAllNotifications()
            ImpulseText {
                id: clearText
                anchors.centerIn: parent
                text: Translation.tr("Clear all")
                font.pixelSize: 13
                color: Impulse.muted
            }
        }
    }
    StyledListView {
        id: feed
        edgeColor: Impulse.base
        popin: false
        animateAppearance: Impulse.motion && !root.compact
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: Math.round(root.feedHeight)
        Layout.preferredHeight: Layout.minimumHeight
        clip: true
        spacing: Impulse.gap
        model: ScriptModel {
            values: root.folded && root.feedHeight <= 73 ? Notifications.appNameList.slice(0, 1) : Notifications.appNameList
        }
        delegate: NotificationGroup {
            id: groupDelegate
            required property int index
            required property var modelData
            notificationGroup: Notifications.groupsByAppName[modelData]
            summaryMode: true
            width: feed.width
            Connections {
                target: root
                function onFoldedChanged() {
                    if (root.folded) groupDelegate.expanded = false
                }
            }
            onExpandedChanged: if (expanded && root.folded) root.expanded = true
        }
        ImpulseText {
            anchors.centerIn: parent
            visible: Notifications.list.length === 0
            text: Translation.tr("No notifications")
            color: Impulse.muted
        }
    }
    ImpulseButton {
        visible: root.compact && (root.extra > 0 || root.expanded)
        Layout.alignment: Qt.AlignHCenter
        implicitWidth: moreRow.implicitWidth + 20
        implicitHeight: Impulse.compactHeight
        buttonRadius: Impulse.controlRadius
        onClicked: {
            root.expanded = !root.expanded
            feed.positionViewAtBeginning()
        }
        RowLayout {
            id: moreRow
            anchors.centerIn: parent
            ImpulseText {
                text: root.expanded ? Translation.tr("Collapse") : Translation.tr("%1 more").arg(root.extra)
                font.pixelSize: 13
                color: Impulse.muted
            }
            MaterialSymbol {
                text: "expand_more"
                rotation: root.expanded ? 180 : 0
                Behavior on rotation { ImpulseMove {} }
                iconSize: 17
                color: Impulse.muted
            }
        }
    }
}
