pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import qs.modules.common

// Sample only the wallpaper. Terminal output, the editor and other widgets
// never enter the blur pass, even when they overlap during a drag.
Item {
    id: root
    required property Item wallpaper
    required property point origin
    readonly property int bleed: Impulse.panelInset

    ShaderEffectSource {
        id: crop
        visible: false
        sourceItem: root.wallpaper
        sourceRect: Qt.rect(root.origin.x - (root.wallpaper?.x ?? 0) - root.bleed,
                            root.origin.y - (root.wallpaper?.y ?? 0) - root.bleed,
                            root.width + 2 * root.bleed, root.height + 2 * root.bleed)
        // Keep the texture small and reuse its allocation across minor resizes.
        width: Math.ceil(sourceRect.width / 96) * 32
        height: Math.ceil(sourceRect.height / 96) * 32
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
            radius: Impulse.cardRadius
        }
    }

    MultiEffect {
        anchors.fill: mask
        source: crop
        autoPaddingEnabled: false
        blurEnabled: true
        blurMax: 32
        blurMultiplier: 0.55
        blur: 1
        maskEnabled: true
        maskSource: mask
    }
}
