pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import qs.modules.common
import qs.modules.ii.background
import qs.services

// Repaint only the wallpaper, never the desktop, widgets or client windows.
// Render at quarter size before the blur. The full-size textures are shared
// with the desktop and the scene is destroyed when the drawer closes.
Rectangle {
    id: root
    color: "#1b202a"
    readonly property bool effects: GraphicsInfo.api !== GraphicsInfo.Software
        && !(GameMode.active && Config.options.gameMode.disableBlur)
    readonly property bool tracking: effects && WallpaperSource.live && Impulse.continuous
        && width > 0 && height > 0
    required property point aim
    property real depthX: tracking ? 2 * aim.x / Math.max(1, width) - 1 : 0
    property real depthY: tracking ? 2 * aim.y / Math.max(1, height) - 1 : 0
    Behavior on depthX { NumberAnimation { duration: Impulse.ms(330); easing.type: Easing.OutCubic } }
    Behavior on depthY { NumberAnimation { duration: Impulse.ms(330); easing.type: Easing.OutCubic } }

    Item {
        id: paper
        anchors.centerIn: parent
        width: Math.max(1, Math.round(root.width * 0.25))
        height: Math.max(1, Math.round(root.height * 0.25))
        layer.enabled: root.effects
        visible: !root.effects
        scale: root.effects ? 1 : 4.1
        Loader {
            id: scene
            anchors.fill: parent
            active: root.width > 0 && root.height > 0 && root.effects && WallpaperSource.live
            readonly property bool ready: !!item && item.status !== ShaderEffect.Error
                && (!WallpaperSource.imported || item.imported)
            visible: ready
            sourceComponent: Orbit {
                interactive: false
                layer.enabled: false
                outputExtent: Math.max(root.width, root.height)
                pointer: Qt.vector2d(root.depthX, root.depthY)
            }
        }
        Image {
            anchors.fill: parent
            source: scene.ready ? "" : WallpaperSource.poster
            sourceSize: root.effects ? Qt.size(paper.width, paper.height) : Qt.size(32, 20)
            asynchronous: !WallpaperSource.imported
            fillMode: Image.PreserveAspectCrop
        }
    }
    MultiEffect {
        anchors.fill: parent
        source: paper
        visible: root.effects
        scale: 1.08
        autoPaddingEnabled: false
        blurEnabled: true
        blurMax: 48
        blur: WallpaperSource.imported ? 0.56 : 1
        saturation: 0.27
    }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: "#790b1220" }
            GradientStop { position: 0.56; color: "#660d1424" }
            GradientStop { position: 1; color: "#910c111e" }
        }
    }
}
