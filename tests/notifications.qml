//@ pragma UseQApplication
import QtQuick
import Quickshell
import qs.services
import qs.modules.ii.sidebarRight

ShellRoot {
    PanelWindow {
        implicitWidth: 400
        implicitHeight: 500
        PanelNotifications { id: panel; compact: true; anchors.fill: parent }
    }

    function findFeed(item) {
        if (item.itemAtIndex) return item
        for (const child of item.children) {
            const feed = findFeed(child)
            if (feed) return feed
        }
        return null
    }

    Timer {
        running: true
        repeat: true
        interval: 600
        property int step: 0
        onTriggered: {
            const n = Notifications
            const group = findFeed(panel)?.itemAtIndex(0)
            switch (step++) {
            case 0:
                if (n.list.length) {
                    if (n.list.length === 1 && n.list[0].summary === "updated" && n.list[0].body === "replacement body"
                            && !n.unread && !n.popupList.length && !n.list[0].actions.length)
                        console.log("NOTIFICATIONS_PASS")
                    else console.error("NOTIFICATIONS_FAIL: history")
                    Qt.quit()
                    return
                }
                Quickshell.execDetached(["notify-send", "-a", "Fixture", "-t", "0", "first"])
                break
            case 1:
                if (n.unread !== 1 || !group) throw Error("Missing first notification")
                group.toggleExpanded()
                break
            case 2:
                if (panel.folded) throw Error("Panel did not expand")
                panel.entrance = 0
                break
            case 3:
                if (group.expanded || !panel.folded) throw Error("Group did not collapse")
                panel.entrance = 1
                group.destroyWithAnimation()
                Quickshell.execDetached(["notify-send", "-a", "Fixture", "-t", "0", "second"])
                break
            case 5:
                if (n.list.length !== 1 || n.list[0].summary !== "second" || n.unread !== 1)
                    throw Error("Incorrect survivor after dismissal")
                n.markAllRead()
                Quickshell.execDetached(["notify-send", "-e", "-t", "180", "temporary"])
                break
            case 7:
                if (n.unread || n.list.length !== 1) throw Error("Stale transient notification")
                // Replace the live entry in place. Reload with the replacement
                // still active to exercise history and server-handle teardown.
                n.cancelTimeout(n.list[0].notificationId)
                Quickshell.execDetached(["notify-send", "-a", "Fixture", "-t", "120", "-r",
                    String(n.list[0].notificationId), "updated", "replacement body"])
                break
            case 8:
                if (n.list.length !== 1 || n.list[0].summary !== "updated"
                        || !n.list[0].popup || n.list[0].body !== "replacement body")
                    throw Error("Incorrect replacement or lost hover pause")
                Quickshell.reload(false)
                break
            }
        }
    }
}
