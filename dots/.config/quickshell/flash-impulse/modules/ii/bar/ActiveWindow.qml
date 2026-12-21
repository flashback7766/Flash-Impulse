pragma ComponentBehavior: Bound
import qs
import qs.services
import "windowActions.js" as Actions
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

Item {
    id: root
    readonly property HyprlandMonitor monitor: Hyprland.monitorFor(root.QsWindow.window?.screen)
    readonly property Toplevel activeWindow: ToplevelManager.activeToplevel

    property string activeWindowAddress: `0x${activeWindow?.HyprlandToplevel?.address}`
    // Monitor IDs need not match their array positions after hotplug.
    readonly property var biggestWindow: monitor?.activeWorkspace
        ? HyprlandData.biggestWindowForWorkspace(monitor.activeWorkspace.id) : null
    // Coming out of the lock screen, a monitor can briefly report a phantom
    // workspace id near INT32_MAX (HyprlandData recovers it within seconds).
    // Shown raw, that read "Workspace 2147483646" here in the meantime.
    readonly property int rawWorkspaceId: monitor?.activeWorkspace?.id ?? 1
    readonly property int shownWorkspaceId: (rawWorkspaceId >= 1 && rawWorkspaceId <= 100) ? rawWorkspaceId : 1

    implicitWidth: colLayout.implicitWidth
    readonly property bool inlineTitle: Appearance.sizes.floatingBar || Appearance.sizes.unifiedBar
    readonly property string appName: {
        if (!inlineTitle) return appId
        if (appId === "com.discord.libdiscord") return "Discord"
        if (appId.toLowerCase() === "chatgpt") return "ChatGPT"
        if (appId.includes(".")) return DesktopEntries.byId(appId)?.name || appId.split(".").pop()
        return appId
    }
    readonly property var focusedClient: root.activeWindow?.activated
        ? HyprlandData.windowByAddress[root.activeWindowAddress] : null
    readonly property var displayedClient: {
        const focused = root.focusedClient
        if (focused?.mapped && !focused.hidden && focused.monitor === root.monitor?.id) return focused
        const fallback = root.biggestWindow
        return fallback?.mapped && !fallback.hidden ? fallback : null
    }
    readonly property var shownClient: menuOpen ? menuTarget : displayedClient
    readonly property string appId: shownClient?.class || shownClient?.initialClass || Translation.tr("Desktop")
    readonly property string caption: shownClient?.title || Translation.tr("Workspace") + " " + shownWorkspaceId
    property bool menuOpen: false
    property var menuTarget: null
    readonly property var currentTarget: menuOpen ? HyprlandData.windowByAddress[menuTarget.address] : null
    readonly property bool validTarget: menuOpen && root.visible && !GlobalStates.screenLocked
        && Actions.matches(currentTarget, menuTarget) && currentTarget.monitor === monitor?.id
        && currentTarget.workspace?.name === menuTarget.workspace?.name
        && Hyprland.toplevels.values.some(t => "0x" + t.address === menuTarget.address)
    onValidTargetChanged: if (!validTarget) menuOpen = false
    onRawWorkspaceIdChanged: menuOpen = false

    function toggleMenu() {
        if (menuOpen) {
            menuOpen = false
            return
        }
        if (!Actions.matches(displayedClient, displayedClient) || GlobalStates.screenLocked) return
        menuTarget = displayedClient
        menuOpen = true
        if (!validTarget) menuOpen = false
    }

    function runAction(verb, workspace) {
        const cmd = validTarget ? Actions.command(currentTarget, menuTarget, verb, workspace) : ""
        menuOpen = false
        if (cmd) Hyprland.dispatch(cmd)
    }

    // Sized off the painted (already elided) text rather than the layout, which
    // stretches to fill the whole left section — a capsule that wide would look
    // like a second bar.
    StandaloneBackdrop {
        anchors {
            left: colLayout.left
            leftMargin: -10 // Matches the +20 width below: 10px of padding on each side
            verticalCenter: colLayout.verticalCenter
        }
        width: Math.max(appIdText.contentWidth, titleText.contentWidth) + 20
        height: colLayout.implicitHeight + 8
    }

    Rectangle {
        anchors.fill: trigger
        radius: Impulse.controlRadius
        color: Qt.alpha(Impulse.accent, root.menuOpen || trigger.pressed ? 0.16 : 0.08)
        opacity: trigger.enabled && (trigger.containsMouse || root.menuOpen) ? 1 : 0
        Behavior on opacity { ImpulseMove { time: 130 } }
        Behavior on color { ColorAnimation { duration: Impulse.ms(110) } }
    }

    GridLayout {
        id: colLayout
        columns: root.inlineTitle ? 3 : 1
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left
        anchors.right: parent.right
        rowSpacing: -4
        columnSpacing: Impulse.gap
        MaterialSymbol {
            visible: root.inlineTitle
            iconSize: 19
            color: Impulse.blue
            text: {
                const name = root.appName.toLowerCase()
                if (/kitty|alacritty|foot|terminal/.test(name)) return "terminal"
                if (/chrom|firefox|brave/.test(name)) return "language"
                if (/discord|telegram|chatgpt/.test(name)) return "forum"
                if (/minecraft|prismlauncher/.test(name)) return "sports_esports"
                if (/code|idea|zed/.test(name)) return "code"
                if (/nautilus|dolphin|thunar/.test(name)) return "folder"
                return "web_asset"
            }
        }
        StyledText {
            id: appIdText
            Layout.fillWidth: !root.inlineTitle
            Layout.maximumWidth: root.inlineTitle ? 132 : Infinity
            font.pixelSize: root.inlineTitle ? 14 : Appearance.font.pixelSize.smaller
            font.variableAxes: root.inlineTitle ? ({"wght": 640, "ROND": 40}) : Appearance.font.variableAxes.main
            color: root.inlineTitle ? Impulse.ink : Appearance.colors.colSubtext
            textFormat: Text.PlainText
            elide: Text.ElideRight
            text: root.appName
        }
        StyledText {
            id: titleText
            visible: !root.inlineTitle || text.length > 0
            Layout.fillWidth: true
            font.pixelSize: root.inlineTitle ? 14 : Appearance.font.pixelSize.small
            color: root.inlineTitle ? Impulse.muted : Appearance.colors.colOnLayer0
            textFormat: Text.PlainText
            elide: Text.ElideRight
            text: {
                if (!root.inlineTitle) return root.caption
                const title = root.caption.trim()
                const app = root.appName.trim().toLowerCase()
                if (title.toLowerCase() === app) return ""
                for (const sep of [" — ", " - ", " – ", " | "]) {
                    if (title.toLowerCase().endsWith(sep + app)) return title.slice(0, -app.length - sep.length)
                }
                return title
            }
        }
    }

    MouseArea {
        id: trigger
        anchors.verticalCenter: parent.verticalCenter
        x: -5
        width: Math.min(root.width, colLayout.implicitWidth) + 10
        height: Math.min(root.height, Impulse.rowHeight)
        enabled: !!root.shownClient && !GlobalStates.screenLocked
        hoverEnabled: enabled
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        Accessible.role: Accessible.Button
        Accessible.name: Translation.tr("Window actions") + " · " + root.appName
        Accessible.onPressAction: root.toggleMenu()
        onClicked: root.toggleMenu()
        onPressAndHold: root.toggleMenu()
    }
    HyprlandFocusGrab {
        windows: [menu.item, root.QsWindow.window]
        active: root.menuOpen && !!menu.item
        onCleared: root.menuOpen = false
    }
    StyledPopup {
        id: menu
        hoverTarget: trigger
        manual: true
        keyboard: true
        open: root.menuOpen
        onCloseRequested: root.menuOpen = false
        Loader {
            anchors.centerIn: parent
            active: menu.active
            sourceComponent: WindowActions {
                client: root.currentTarget ?? root.menuTarget
                appName: root.menuTarget?.class === root.appId ? root.appName : (root.menuTarget?.class ?? "")
                onInvoke: (action, workspace) => root.runAction(action, workspace)
            }
        }
    }
}
