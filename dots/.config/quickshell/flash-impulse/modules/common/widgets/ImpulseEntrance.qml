import QtQuick
import qs.modules.common

// Each row samples the same reversible timeline. Never animate layout geometry
// or scale native text. Leave the first frame renderable for font uploads.
Translate {
    required property real progress
    required property real delay
    property real distance: 16
    readonly property real phase: Impulse.phase(progress, delay, delay + 0.64)
    readonly property real alpha: 0.12 + 0.88 * Impulse.phase(progress, delay, delay + 0.44)
    x: distance * (1 - phase)
}
