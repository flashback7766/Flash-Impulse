pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import qs.modules.common

// Sample only the wallpaper. Widget content, the editor and other widgets
// never enter the blur pass, even when they overlap during a drag.
Item {
    id: root
    required property Item wallpaper
    required property point origin
    required property real strength
    required property real cornerRadius
    readonly property int bleed: Impulse.panelInset

    ShaderEffectSource {
        id: crop
        visible: false
        sourceItem: root.wallpaper
        sourceRect: Qt.rect(root.origin.x - (root.wallpaper?.x ?? 0) - root.bleed,
                            root.origin.y - (root.wallpaper?.y ?? 0) - root.bleed,
                            root.width + 2 * root.bleed, root.height + 2 * root.bleed)
        // Keep the texture small and reuse its allocation across minor resizes.
        width: Math.max(32, Math.ceil(sourceRect.width / 96) * 32)
        height: Math.max(32, Math.ceil(sourceRect.height / 96) * 32)
        textureSize: Qt.size(width, height)
        smooth: true
    }

    Item {
        id: mask
        anchors.fill: parent
        anchors.margins: -root.bleed
        visible: false
        layer.enabled: true
        Rectangle {
            anchors.fill: parent
            anchors.margins: root.bleed
            radius: root.cornerRadius
        }
    }

    MultiEffect {
        anchors.fill: mask
        source: crop
        autoPaddingEnabled: false
        blurEnabled: true
        // Keep the blur chain fixed while dragging. Blend out the small
        // texture near zero so the last step to the original stays smooth.
        blurMax: 48
        blurMultiplier: 0.55
        blur: root.strength / 100
        opacity: Math.min(1, root.strength / 15)
        maskEnabled: true
        maskSource: mask
    }
}
