import QtQuick
import qs.modules.common

// Feedback stays inside the target. Scaling the entire button also scales
// native text and moves the cursor target during a press.
RippleButton {
    pressScale: 1
    rippleEnabled: false
    buttonRadius: Impulse.controlRadius
    colBackground: "transparent"
    colBackgroundHover: Impulse.surface
    colBackgroundToggled: Impulse.warmTint
    colBackgroundToggledHover: Qt.alpha(Impulse.accent, 0.19)
    buttonColor: down ? Impulse.field : toggled
        ? (hovered ? colBackgroundToggledHover : colBackgroundToggled)
        : (hovered ? colBackgroundHover : colBackground)
}
