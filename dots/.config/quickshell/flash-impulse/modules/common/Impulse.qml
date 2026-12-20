pragma Singleton
import QtQuick
import Quickshell
import qs.services

// The two horizontal layouts share the warm/cool pair in the Flash-Impulse logo.
Singleton {
    readonly property bool motion: !(GameMode.active && Config.options.gameMode.disableAnimations)
    readonly property bool continuous: motion && !GameMode.active && !GameMode.saving
    function ms(normal) {
        return motion ? Math.round(normal * (GameMode.saving ? 0.65 : 1)) : 0
    }
    function stagger(progress, delay) {
        return Math.max(0, Math.min(1, (progress - delay) / (1 - delay)))
    }

    readonly property bool dark: Appearance.m3colors.darkmode
    readonly property color base: dark ? "#191b20" : "#f8f6f1"
    readonly property color bar: dark ? "#f91b1d22" : "#faf9f8f4"
    readonly property color surface: dark ? "#26292f" : "#eae9e5"
    readonly property color field: dark ? "#33363e" : "#dfdfdd"
    readonly property color line: dark ? "#22ffffff" : "#24242529"
    readonly property color ink: dark ? "#f5f2ef" : "#22252b"
    readonly property color muted: dark ? "#b9bbc1" : "#575b63"
    readonly property color warm: dark ? "#ffb180" : "#ffae74"
    readonly property color cool: dark ? "#adcff0" : "#b7d7f4"
    readonly property color warmTint: dark ? "#53382a" : "#ffdcc5"
    readonly property color coolTint: dark ? "#2d455a" : "#d1e7f9"
    readonly property color accent: dark ? warm : "#843c13"
    readonly property color blue: dark ? cool : "#244e72"
    readonly property color warmInk: "#472109"
    readonly property color coolInk: "#153750"
    readonly property color media: dark ? "#d6d9ff" : "#4c527d"
    readonly property color mediaInk: dark ? "#242841" : "#faf8ff"
}
