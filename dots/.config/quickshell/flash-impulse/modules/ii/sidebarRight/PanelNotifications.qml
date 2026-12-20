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
    Behavior on feedHeight { enabled: root.entrance > 0; ImpulseMove { time: 320 } }
    readonly property bool folded: compact && !expanded
    readonly property int extra: Math.max(0, Notifications.appNameList.length - 1)
    spacing: 6
    Layout.minimumHeight: implicitHeight

    onEntranceChanged: if (entrance === 0) {
        expanded = false
        feed.positionViewAtBeginning()
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: 4
        spacing: 8
        ImpulseText {
            text: Translation.tr("Notifications")
            font.pixelSize: 17
            weight: 670
        }
        Rectangle {
            id: badge
            transform: ImpulsePop { id: badgePop; item: badge; strength: 0.25 }
            implicitWidth: Math.max(21, countLabel.implicitWidth + 10)
            implicitHeight: 21
            radius: 11
            color: Impulse.field
            ImpulseText {
                id: countLabel
                onTextChanged: badgePop.play()
                anchors.centerIn: parent
                text: Notifications.list.length
                font.pixelSize: 12
                weight: 650
            }
        }
        Item { Layout.fillWidth: true }
        PanelAction {
            implicitWidth: 32
            implicitHeight: 32
            colBackground: "transparent"
            symbol: Notifications.silent ? "notifications_paused" : "notifications"
            hint: Translation.tr("Do not disturb")
            toggled: Notifications.silent
            onClicked: Notifications.silent = !Notifications.silent
        }
        RippleButton {
            implicitWidth: clearText.implicitWidth + 10
            implicitHeight: 32
            buttonRadius: 14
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
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: Math.round(root.feedHeight)
        Layout.preferredHeight: Layout.minimumHeight
        clip: true
        spacing: 7
        model: ScriptModel {
            values: root.folded && root.feedHeight <= 73 ? Notifications.appNameList.slice(0, 1) : Notifications.appNameList
        }
        delegate: NotificationGroup {
            required property int index
            required property var modelData
            notificationGroup: Notifications.groupsByAppName[modelData]
            summaryMode: true
            width: feed.width
            onExpandedChanged: if (expanded && root.folded) root.expanded = true
        }
        ImpulseText {
            anchors.centerIn: parent
            visible: Notifications.list.length === 0
            text: Translation.tr("No notifications")
            color: Impulse.muted
        }
    }
    RippleButton {
        visible: root.compact && (root.extra > 0 || root.expanded)
        Layout.alignment: Qt.AlignHCenter
        implicitWidth: moreRow.implicitWidth + 20
        implicitHeight: 30
        buttonRadius: 15
        onClicked: {
            root.expanded = !root.expanded
            feed.positionViewAtBeginning()
            if (root.folded && feed.itemAtIndex(0)) feed.itemAtIndex(0).expanded = false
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
