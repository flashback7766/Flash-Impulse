pragma ComponentBehavior: Bound
import QtQuick
import Qt5Compat.GraphicalEffects
import qs.modules.common
import qs.modules.common.widgets

// Keep the outgoing glyph alive until the replacement has arrived. Switching
// back mid-flight just reverses the same two slots, including on pointer exit.
Item {
    id: root
    required property string icon
    required property string caption
    required property color ink
    required property color iconInk
    required property bool monochrome
    required property bool nerdFont
    readonly property string desired: icon ? "i" + icon : "t" + caption
    property string first: ""
    property string second: ""
    property bool ready: false
    property real mix: 0

    function updateGlyph() {
        if (!ready) return
        if (desired === first) mix = 0
        else if (desired === second) mix = 1
        else if (mix <= 0.5) {
            second = desired
            mix = 1
        } else {
            first = desired
            mix = 0
        }
    }
    Component.onCompleted: {
        first = desired
        ready = true
    }
    onDesiredChanged: if (ready) Qt.callLater(root.updateGlyph)
    Behavior on mix {
        enabled: Impulse.motion
        NumberAnimation { duration: Impulse.ms(215); easing.type: Easing.InOutSine }
    }
    Repeater {
        model: 2
        delegate: Item {
            id: slot
            required property int index
            readonly property string glyph: index ? root.second : root.first
            readonly property bool isIcon: glyph.startsWith("i")
            anchors.fill: parent
            opacity: index ? root.mix : 1 - root.mix
            visible: opacity > 0
            transform: Translate {
                y: (slot.isIcon ? -5 : 5) * (1 - slot.opacity)
            }
            Image {
                id: appImage
                anchors.centerIn: parent
                source: slot.isIcon ? slot.glyph.slice(1) : ""
                sourceSize: Qt.size(36, 36)
                width: 18
                height: 18
                visible: slot.isIcon && status === Image.Ready
                scale: 0.84 + 0.16 * slot.opacity
                layer.enabled: root.monochrome && visible
                layer.effect: ColorOverlay { color: root.iconInk }
            }
            ImpulseText {
                anchors.centerIn: parent
                visible: !slot.isIcon || appImage.status === Image.Error
                text: slot.isIcon ? root.caption : slot.glyph.slice(1)
                font.family: root.nerdFont ? Appearance.font.family.iconNerd : Appearance.font.family.main
                font.pixelSize: 14
                weight: 620
                color: root.ink
            }
        }
    }
}
