pragma Singleton
pragma ComponentBehavior: Bound

import qs.modules.common
import qs
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

/**
 * Provides extra features not in Quickshell.Services.Notifications:
 *  - Persistent storage
 *  - Popup notifications, with timeout
 *  - Notification groups by app
 */
Singleton {
	id: root
    component Notif: QtObject {
        required property int notificationId
        property list<var> actions: []
        property bool popup: false
        property bool unread: false
        property bool isTransient: false
        property string appIcon: ""
        property string appName: ""
        property string body: ""
        property string image: ""
        property string cachedIcon: ""
        property bool caching: false
        property string summary: ""
        property double time
        property string urgency: "normal"
        property Timer timer
    }

    // Provider handles belong to one shell process. Persist only a bounded
    // thumbnail of the rendered icon, never the original notification payload.
    readonly property string iconDirectory: Directories.notificationsPath.replace(/[^/]+$/, "icons/")
    function persistentImage(image) {
        return typeof image === "string" && !image.startsWith("image://qsimage/") ? image : "";
    }
    function cacheIcon(source, item) {
        if (!source.startsWith("image://qsimage/") || !item.Window.window?.visible) return;
        const notif = root.list.find(n => n.image === source && !n.isTransient);
        if (!notif || notif.caching || notif.cachedIcon) return;
        notif.caching = true;
        if (!item.grabToImage(result => {
            if (!notif || !root.list.includes(notif)) return;
            notif.caching = false;
            if (notif.image !== source) return;
            const file = root.iconDirectory + Math.floor(notif.time) + "-" + notif.notificationId + ".png";
            if (result.saveToFile(file)) {
                notif.cachedIcon = "file://" + file;
                notifFileView.setText(root.stringifyList(root.list));
            }
        }, Qt.size(96, 96))) notif.caching = false;
    }
    function removeIcons(items) {
        const paths = items.map(n => n.cachedIcon || n.image)
            .filter(img => img?.startsWith("file://" + root.iconDirectory))
            .map(img => img.slice(7))
            .filter(path => /^\d+-\d+\.png$/.test(path.slice(root.iconDirectory.length)));
        if (paths.length) Quickshell.execDetached(["rm", "-f", "--", ...paths]);
    }

    function notifToJSON(notif) {
        return {
            "notificationId": notif.notificationId,
            "actions": notif.actions,
            "appIcon": notif.appIcon,
            "appName": notif.appName,
            "body": notif.body,
            "image": notif.cachedIcon || root.persistentImage(notif.image),
            "summary": notif.summary,
            "time": notif.time,
            "urgency": notif.urgency,
        }
    }
    function notifToString(notif) {
        return JSON.stringify(notifToJSON(notif), null, 2);
    }

    component NotifTimer: Timer {
        required property int notificationId
        interval: 7000
        running: true
        onTriggered: root.timeoutNotification(notificationId)
    }

    property bool silent: false
    readonly property int unread: list.filter(n => n.unread).length
    property var filePath: Directories.notificationsPath
    property list<Notif> list: []
    property var popupList: list.filter((notif) => notif.popup);
    property bool popupInhibited: (GlobalStates?.sidebarRightOpen ?? false) || silent
    Component {
        id: liveNotifComponent
        // Restored records have no live D-Bus object. Only bind live records
        // to a server handle so replacements from the same sender still work.
        Notif {
            id: wrapper
            required property Notification notification
            actions: wrapper.notification?.actions.map(action => ({
                identifier: action.identifier, text: action.text
            })) ?? []
            isTransient: wrapper.notification?.transient ?? false
            appIcon: wrapper.notification?.appIcon ?? ""
            appName: wrapper.notification?.appName ?? ""
            body: wrapper.notification?.body ?? ""
            image: wrapper.notification?.image ?? ""
            summary: wrapper.notification?.summary ?? ""
            urgency: String(wrapper.notification?.urgency ?? "normal")

            onNotificationChanged: {
                if (notification === null) {
                    root.discardNotification(notificationId);
                }
            }
        }
    }
    Component {
        id: notifComponent
        Notif {}
    }
    Component {
        id: notifTimerComponent
        NotifTimer {}
    }

    function stringifyList(list) {
        return JSON.stringify(list.filter(n => !n.isTransient).map((notif) => notifToJSON(notif)), null, 2);
    }
    
    function appNameListForGroups(groups) {
        return Object.keys(groups).sort((a, b) => {
            // Sort by time, descending
            return groups[b].time - groups[a].time;
        });
    }

    function groupsForList(list) {
        const groups = Object.create(null);
        list.forEach((notif) => {
            if (!groups[notif.appName]) {
                groups[notif.appName] = {
                    appName: notif.appName,
                    appIcon: notif.appIcon,
                    notifications: [],
                    time: 0
                };
            }
            groups[notif.appName].notifications.push(notif);
            // Always set to the latest time in the group
            groups[notif.appName].time = Math.max(groups[notif.appName].time, notif.time);
        });
        return groups;
    }

    property var groupsByAppName: groupsForList(root.list)
    property var popupGroupsByAppName: groupsForList(root.popupList)
    property list<string> appNameList: appNameListForGroups(root.groupsByAppName)
    property list<string> popupAppNameList: appNameListForGroups(root.popupGroupsByAppName)

    // Quickshell's notification IDs starts at 1 on each run, while saved notifications
    // can already contain higher IDs. This is for avoiding id collisions
    property int idOffset
    signal initDone();
    signal notify(notification: var);
    signal discard(id: int);
    signal discardAll();
    signal timeout(id: var);

	NotificationServer {
        id: notifServer
        // actionIconsSupported: true
        actionsSupported: true
        bodyHyperlinksSupported: true
        bodyImagesSupported: true
        bodyMarkupSupported: true
        bodySupported: true
        imageSupported: true
        keepOnReload: false
        persistenceSupported: true

        onNotification: (notification) => {
            // Inhibited transient notices have neither a popup timer nor a history entry.
            if (root.popupInhibited && notification.transient) return;
            notification.tracked = true
            const newNotifObject = liveNotifComponent.createObject(root, {
                "notificationId": notification.id + root.idOffset,
                "notification": notification,
                "time": Date.now(),
            });
			root.list = [...root.list, newNotifObject];

            // Popup
            if (!root.popupInhibited) {
                newNotifObject.popup = true;
                if (notification.expireTimeout != 0) {
                    newNotifObject.timer = notifTimerComponent.createObject(newNotifObject, {
                        "notificationId": newNotifObject.notificationId,
                        "interval": notification.expireTimeout < 0 ? (Config?.options.notifications.timeout ?? 7000) : notification.expireTimeout,
                    });
                }
                newNotifObject.unread = true;
            }
            root.notify(newNotifObject);
            // console.log(notifToString(newNotifObject));
            notifFileView.setText(stringifyList(root.list));
        }
    }

    function markAllRead() {
        root.list.forEach(n => n.unread = false);
    }

    function discardNotification(id) {
        console.log("[Notifications] Discarding notification with ID: " + id);
        const index = root.list.findIndex((notif) => notif.notificationId === id);
        const notifServerIndex = notifServer.trackedNotifications.values.findIndex((notif) => notif.id + root.idOffset === id);
        if (index === -1) return;
        const removed = root.list[index];
        root.removeIcons([removed]);
        root.list = root.list.filter(n => n !== removed);
        removed.timer?.stop();
        removed.destroy();
        notifFileView.setText(stringifyList(root.list));
        if (notifServerIndex !== -1) {
            notifServer.trackedNotifications.values[notifServerIndex].dismiss()
        }
        root.discard(id); // Emit signal
    }

    function discardAllNotifications() {
        const removed = root.list.slice();
        root.removeIcons(removed);
        root.list = [];
        removed.forEach(n => {
            n.timer?.stop();
            n.destroy();
        });
        notifFileView.setText(stringifyList(root.list));
        notifServer.trackedNotifications.values.slice().forEach((notif) => {
            notif.dismiss()
        })
        root.discardAll();
    }

    function cancelTimeout(id) {
        const index = root.list.findIndex((notif) => notif.notificationId === id);
        if (root.list[index] != null)
            root.list[index].timer?.stop();
    }

    function timeoutNotification(id) {
        const notif = root.list.find(n => n.notificationId === id);
        if (!notif?.popup) return;
        notif.timer?.stop();
        if (notif.isTransient) {
            root.discardNotification(id);
            return;
        }
        notif.popup = false;
        root.timeout(id);
    }

    function timeoutAll() {
        root.popupList.slice().forEach(n => root.timeoutNotification(n.notificationId));
    }

    function attemptInvokeAction(id, notifIdentifier) {
        console.log("[Notifications] Attempting to invoke action with identifier: " + notifIdentifier + " for notification ID: " + id);
        const notifServerIndex = notifServer.trackedNotifications.values.findIndex((notif) => notif.id + root.idOffset === id);
        console.log("Notification server index: " + notifServerIndex);
        if (notifServerIndex !== -1) {
            const notifServerNotif = notifServer.trackedNotifications.values[notifServerIndex];
            const action = notifServerNotif.actions.find((action) => action.identifier === notifIdentifier);
            // console.log("Action found: " + JSON.stringify(action));
            if (!action) return;
            action.invoke()
        } 
        else {
            console.log("Notification not found in server: " + id)
        }
        root.discardNotification(id);
    }

    function refresh() {
        notifFileView.reload()
    }

    Component.onCompleted: {
        Quickshell.execDetached(["mkdir", "-p", "-m", "700", root.iconDirectory]);
        refresh()
    }

    FileView {
        id: notifFileView
        path: Qt.resolvedUrl(filePath)
        onLoaded: {
            const fileContents = notifFileView.text()
            let history;
            try {
                history = JSON.parse(fileContents || "[]");
                if (!Array.isArray(history)) return;
            } catch (e) {
                console.warn("[Notifications] Unreadable history");
                return;
            }
            root.list = history.filter(notif => Number.isInteger(notif?.notificationId)).map(notif => {
                return notifComponent.createObject(root, {
                    "notificationId": notif.notificationId,
                    "actions": [], // Notification actions are meaningless if they're not tracked by the server or the sender is dead
                    "appIcon": notif.appIcon ?? "",
                    "appName": notif.appName ?? "",
                    "body": notif.body ?? "",
                    "image": root.persistentImage(notif.image),
                    "summary": notif.summary ?? "",
                    "time": notif.time ?? 0,
                    "urgency": String(notif.urgency ?? "normal"),
                });
            });
            // Find largest notificationId
            let maxId = 0
            root.list.forEach((notif) => {
                maxId = Math.max(maxId, notif.notificationId)
            })

            console.log("[Notifications] File loaded")
            root.idOffset = maxId
            root.initDone()
        }
        onLoadFailed: (error) => {
            if(error == FileViewError.FileNotFound) {
                console.log("[Notifications] File not found, creating new file.")
                root.list = []
                notifFileView.setText(stringifyList(root.list));
            } else {
                console.log("[Notifications] Error loading file: " + error)
            }
        }
    }
}
