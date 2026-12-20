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
        readonly property bool horizontal: Appearance.sizes.floatingBar || Appearance.sizes.unifiedBar
        columns: horizontal ? 2 : 1

        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left
        anchors.right: parent.right
        rowSpacing: -4
        columnSpacing: 8

        StyledText {
            id: appIdText
            Layout.fillWidth: !colLayout.horizontal
            Layout.maximumWidth: colLayout.horizontal ? 110 : Infinity
            font.pixelSize: colLayout.horizontal ? 14 : Appearance.font.pixelSize.smaller
            font.weight: colLayout.horizontal ? Font.DemiBold : Font.Normal
            color: Appearance.colors.colSubtext
            textFormat: Text.PlainText
            elide: Text.ElideRight
            text: root.focusingThisMonitor && root.activeWindow?.activated && root.biggestWindow ? 
                root.activeWindow?.appId :
                (root.biggestWindow?.class) ?? Translation.tr("Desktop")

        }

        StyledText {
            id: titleText
            Layout.fillWidth: true
            font.pixelSize: Appearance.font.pixelSize.small
            color: Appearance.colors.colOnLayer0
            textFormat: Text.PlainText
            elide: Text.ElideRight
            text: root.focusingThisMonitor && root.activeWindow?.activated && root.biggestWindow ? 
                root.activeWindow?.title :
                (root.biggestWindow?.title) ?? `${Translation.tr("Workspace")} ${root.shownWorkspaceId}`
        }

    }

}
