import QtQuick
import qs.modules.common

// Keep adjacent cards aligned at the same height. Grow typography in small
// steps during resize, with a width limit for tall, narrow widgets.
Item {
    required property bool editing
    required property var settings
    readonly property color ink: settings.ink || Impulse.ink
    readonly property color muted: settings.ink ? Qt.alpha(ink, 0.76) : Impulse.muted
    readonly property color accent: settings.accent || Impulse.accent
    readonly property color highlight: settings.accent || Impulse.warm
    readonly property color highlightInk: highlight.hslLightness < 0.48 ? "#ffffff" : Impulse.warmInk
    readonly property real textScale: (settings.scale ?? 100) / 100
    readonly property real fitScale: Math.min(textScale, Math.max(1, unit / 158))
    readonly property int textAlign: [Text.AlignLeft, Text.AlignLeft, Text.AlignHCenter, Text.AlignRight][settings.align ?? 0]
    clip: true

    readonly property bool wide: width >= 2.4 * height
    readonly property bool tall: height >= 1.15 * width
    readonly property real unit: Math.min(width * 0.64, height)
    readonly property int naturalInset: unit < 125 ? Impulse.controlInset
        : unit < 170 ? Impulse.cardInset : unit < 260 ? Impulse.panelInset
        : unit < 380 ? Impulse.pageInset : 24
    readonly property int inset: Math.min(Math.floor(Math.min(width, height) / 6), Math.round(naturalInset * settings.padding / 100))
    readonly property int gap: Math.round(Math.min(14, Math.max(6, unit / 20)) * (settings.spacing ?? 100) / 100)
    readonly property int captionSize: Math.round(fitScale * Math.min(16, Math.max(12, 10 + Math.round(unit / 74))))
    readonly property int bodySize: Math.round(fitScale * Math.min(21, Math.max(14, 10 + Math.round(unit / 40))))
    readonly property int titleSize: Math.round(fitScale * Math.min(28, Math.max(16, 11 + Math.round(unit / 28))))
    readonly property int controlSize: unit < 145 ? Impulse.compactHeight
        : unit < 180 ? Impulse.controlHeight : unit < 250 ? Impulse.rowHeight : Impulse.touchHeight
}
