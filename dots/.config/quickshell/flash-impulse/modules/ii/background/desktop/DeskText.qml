import QtQuick
import qs.modules.common
import qs.modules.common.widgets

ImpulseText {
    required property DeskSurface widget
    property string familyOverride: widget.settings.font
    readonly property int adjustedWeight: Math.min(900, Math.max(200, weight + widget.settings.weight - 550))
    font.family: familyOverride || (cyrillic ? "Roboto" : Appearance.font.family.main)
    font.weight: familyOverride || cyrillic ? adjustedWeight : Font.Normal
    font.variableAxes: familyOverride || cyrillic ? ({}) : ({"wght": adjustedWeight, "ROND": 40, "opsz": 14})
    color: widget.ink
}
