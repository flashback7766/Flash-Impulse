pragma Singleton
import QtQuick
import Quickshell
import qs.services

// Shared surfaces and motion policy for every Flash-Impulse window.
Singleton {
    readonly property bool motion: !(GameMode.active && Config.options.gameMode.disableAnimations)
    readonly property bool continuous: motion && !GameMode.active && !GameMode.saving
    function scaledMs(normal) {
        return Math.round(normal * (GameMode.saving ? 0.65 : 1))
    }
    function ms(normal) {
        return motion ? scaledMs(normal) : 0
    }

    // Smooth both ends of a segment, including when travelling backwards.
    function phase(value: real, start: real, end: real): real {
        const t = Math.max(0, Math.min(1, (value - start) / (end - start)))
        return t * t * (3 - 2 * t)
    }

    readonly property bool dark: Appearance.m3colors.darkmode
    readonly property color base: dark ? "#151618" : "#f6f5f1"
    readonly property color bar: dark ? "#fc161719" : "#faf9f8f4"
    readonly property color surface: dark ? "#222427" : "#e8e7e3"
    readonly property color card: dark ? "#1d1e20" : "#efeeea"
    readonly property color raised: dark ? "#2a2c2f" : "#e2e1dc"
    // Spacing follows the content hierarchy, independent of corner rounding.
    readonly property int textGap: 2
    readonly property int tightGap: 4
    readonly property int iconGap: 6
    readonly property int gap: 8
    readonly property int groupGap: 12
    readonly property int sectionGap: 16
    readonly property int controlInset: 10
    readonly property int cardInset: 12
    readonly property int panelInset: 16
    readonly property int pageInset: 20
    readonly property int wideInset: 32
    function pageMargin(width: real): int {
        return width < 740 ? pageInset : wideInset
    }

    readonly property int smallRadius: 5
    readonly property int controlRadius: 7
    readonly property int cardRadius: 10
    readonly property int panelRadius: 12

    readonly property int compactHeight: 32
    readonly property int controlHeight: 36
    readonly property int rowHeight: 40
    readonly property int touchHeight: 44
    readonly property color field: dark ? "#36383b" : "#dfdfdd"
    readonly property color line: dark ? "#24ffffff" : "#24242529"
    readonly property color ink: dark ? "#f5f4f1" : "#22252b"
    readonly property color muted: dark ? "#adafb3" : "#575b63"
    readonly property color warm: dark ? "#ffa15f" : "#ff9c52"
    readonly property color cool: dark ? "#adcff0" : "#b7d7f4"
    readonly property color warmTint: dark ? "#35271f" : "#ffe5cf"
    readonly property color accent: dark ? warm : "#933c06"
    readonly property color blue: dark ? cool : "#244e72"
    readonly property color danger: dark ? "#ffb1a5" : "#b02d20"
    readonly property color warmInk: "#2c1605"
}
