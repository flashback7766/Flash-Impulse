pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import qs.modules.common
import qs.modules.common.widgets
import qs.services
import "drawer.js" as Drawer

Popup {
    id: root
    required property var pins
    required property bool inFolder
    signal launch(var entry)
    signal pin(var item)
    signal extract(var item)
    signal dissolve(var item)
    signal rename(var item)
    property var item
    readonly property bool pinned: !!item && Array.from(pins, Drawer.idOf).includes(item.id)
    readonly property var options: {
        if (!item) return []
        if (item.members) return [
            { label: Translation.tr("Rename folder"), icon: "edit", run: () => rename(item) },
            { label: Translation.tr("Ungroup apps"), icon: "folder_off", run: () => dissolve(item) }
        ]
        const list = [
            { label: Translation.tr("Open"), icon: "open_in_new", run: () => launch(item.entry) },
            { label: pinned ? Translation.tr("Unpin app") : Translation.tr("Pin app"),
              icon: pinned ? "keep_off" : "keep", run: () => pin(item) }
        ]
        if (inFolder) list.push({ label: Translation.tr("Remove from folder"), icon: "folder_open", run: () => extract(item) })
        for (const action of item.entry?.actions ?? [])
            list.push({ label: action.name, icon: "arrow_outward", run: () => launch(action) })
        return list
    }

    function show(app, px, py) {
        item = app
        x = Math.max(8, Math.min(parent.width - width - 8, px))
        y = Math.max(8, Math.min(parent.height - height - 8, py))
        open()
        list.currentIndex = 0
        list.forceActiveFocus()
    }
    function execute(index) {
        const option = options[index]
        close()
        option?.run()
    }
    modal: true
    dim: false
    focus: true
    padding: Impulse.iconGap
    width: Math.min(268, parent.width - 16)
    height: Math.min(parent.height - 16, options.length * Impulse.touchHeight + 2 * padding)
    background: Rectangle { color: Impulse.base; radius: Impulse.panelRadius; border.color: Impulse.line }
    enter: Transition {
        ImpulseMove { property: "opacity"; from: 0; to: 1; time: 135 }
        ImpulseMove { property: "scale"; from: 0.955; to: 1; time: 145 }
    }

    contentItem: ListView {
        id: list
        clip: true
        model: root.options
        keyNavigationWraps: true
        Keys.onReturnPressed: root.execute(currentIndex)
        Keys.onEnterPressed: root.execute(currentIndex)
        delegate: Rectangle {
            id: row
            required property int index
            required property var modelData
            width: list.width
            height: Impulse.touchHeight
            radius: Impulse.controlRadius
            color: row.ListView.isCurrentItem ? Impulse.warmTint : "transparent"
            Behavior on color { ColorAnimation { duration: Impulse.ms(115) } }
            MaterialSymbol {
                anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                iconSize: 20
                text: row.modelData.icon
                color: row.ListView.isCurrentItem ? Impulse.accent : Impulse.muted
            }
            ImpulseText {
                anchors { fill: parent; leftMargin: 40; rightMargin: 8 }
                text: row.modelData.label
                color: row.ListView.isCurrentItem ? Impulse.accent : Impulse.ink
            }
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: list.currentIndex = row.index
                onClicked: root.execute(row.index)
            }
        }
    }
}
