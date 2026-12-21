pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import qs.services

Rectangle {
    id: root
    required property var options
    required property real limit
    property alias selectedIndex: list.currentIndex
    readonly property int count: list.count
    signal picked(string command)
    function acceptSelectedWord() {
        if (options[list.currentIndex]) picked(options[list.currentIndex].name)
    }

    readonly property bool shown: count > 0
    enabled: shown
    visible: shown || implicitHeight > 0
    implicitHeight: shown ? Math.min(limit, count * 50 + 2 * Impulse.iconGap) : 0
    opacity: shown ? 1 : 0
    Behavior on implicitHeight { ImpulseMove { time: root.shown ? 165 : 120 } }
    Behavior on opacity { ImpulseMove { time: 110 } }
    color: Impulse.card
    radius: Impulse.cardRadius
    clip: true
    StyledListView {
        id: list
        anchors.fill: parent
        anchors.margins: Impulse.iconGap
        edgeColor: Impulse.card
        model: root.options
        animateAppearance: false
        clip: true
        keyNavigationEnabled: false
        highlightMoveDuration: Impulse.ms(95)
        spacing: 0
        reuseItems: true
        onModelChanged: {
            currentIndex = 0
            positionViewAtBeginning()
        }
        delegate: ImpulseButton {
            id: entry
            required property var modelData
            width: list.width - Impulse.iconGap
            implicitHeight: 50
            toggled: ListView.isCurrentItem
            Accessible.name: modelData.name
            onClicked: root.picked(modelData.name)
            contentItem: RowLayout {
                spacing: Impulse.gap
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.leftMargin: Impulse.controlInset
                    spacing: Impulse.textGap
                    ImpulseText {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: entry.modelData.displayName || entry.modelData.name
                        color: entry.toggled ? Impulse.accent : Impulse.ink
                        weight: 660
                    }
                    ImpulseText {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: String(entry.modelData.description ?? "").split("\n")[0]
                        font.pixelSize: 12
                        color: Impulse.muted
                    }
                }
                MaterialSymbol {
                    Layout.rightMargin: Impulse.controlInset
                    text: "keyboard_tab"
                    iconSize: 17
                    opacity: entry.toggled || entry.hovered ? 1 : 0
                    Behavior on opacity { ImpulseMove { time: 125 } }
                    color: Impulse.muted
                }
            }
            StyledToolTip { text: entry.modelData.description ?? "" }
        }
    }
}
