import qs.services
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
    property bool focusingThisMonitor: HyprlandData.activeWorkspace?.monitor == monitor?.name
    property var biggestWindow: HyprlandData.biggestWindowForWorkspace(HyprlandData.monitors[root.monitor?.id]?.activeWorkspace.id)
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
    readonly property string appId: (root.focusingThisMonitor && root.activeWindow?.activated && root.biggestWindow
        ? root.activeWindow?.appId : root.biggestWindow?.class) || Translation.tr("Desktop")
    readonly property string caption: (root.focusingThisMonitor && root.activeWindow?.activated && root.biggestWindow
        ? root.activeWindow?.title : root.biggestWindow?.title) || Translation.tr("Workspace") + " " + root.shownWorkspaceId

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

    GridLayout {
        id: colLayout
        transform: Translate { id: titleOffset }
        Connections {
            target: root
            function onAppNameChanged() {
                if (root.inlineTitle && root.visible && Impulse.motion) enter.restart()
            }
        }
        ImpulseMove { id: enter; target: titleOffset; property: "x"; from: -9; to: 0 }
        columns: root.inlineTitle ? 3 : 1
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left
        anchors.right: parent.right
        rowSpacing: -4
        columnSpacing: 8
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
}
