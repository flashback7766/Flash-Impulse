import QtQuick
import qs.modules.common

StyledText {
    // Translate the glyphs, never the x/y owned by a parent Layout.
    property bool roll: false
    property int weight: 530
    // The bundled Google Sans Flex is a Latin subset. Shape the entire
    // Russian label with one family, including its digits and punctuation.
    readonly property bool cyrillic: /[А-Яа-яЁё]/.test(text) && Appearance.font.family.main === "Google Sans Flex"
    font.family: cyrillic ? "Roboto" : Appearance.font.family.main
    font.pixelSize: 14
    font.weight: cyrillic ? (weight >= 630 ? Font.Bold : weight >= 510 ? Font.Medium : Font.Normal) : Font.Normal
    font.variableAxes: cyrillic ? ({}) : ({"wght": weight, "ROND": 40, "opsz": 14})
    textFormat: Text.PlainText
    elide: Text.ElideRight
    color: Impulse.ink
    property bool animateInk: true
    Behavior on color { enabled: animateInk; ColorAnimation { duration: Impulse.ms(145) } }
    transform: Translate { id: baseline }
    onTextChanged: if (roll && visible && Impulse.motion) slide.restart()
    ImpulseMove {
        id: slide
        target: baseline
        property: "y"
        from: 5
        to: 0
        time: 210
    }
}
