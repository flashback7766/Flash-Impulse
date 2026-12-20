import qs.modules.common.widgets
import qs.modules.common
import QtQuick
import QtQuick.Layouts

RowLayout {
    id: root

    // StyledToolTip looks for `hovered` on its parent; a bare RowLayout has no
    // such property, so the tooltip's visible-condition sees `undefined`,
    // treats that as "no hover tracking needed" and shows permanently.
    property alias hovered: rootHoverHandler.hovered
    HoverHandler {
        id: rootHoverHandler
    }
    property string text: ""
    property string suffix: ""
    property string icon
    signal valueModified()
    property alias value: spinBoxWidget.value
    property alias stepSize: spinBoxWidget.stepSize
    property alias from: spinBoxWidget.from
    property alias to: spinBoxWidget.to
    spacing: Impulse.gap
    Layout.leftMargin: 8
    Layout.rightMargin: 8

    RowLayout {
        spacing: Impulse.gap
        OptionalMaterialSymbol {
            icon: root.icon
            opacity: root.enabled ? 1 : 0.4
        }
        StyledText {
            id: labelWidget
            Layout.fillWidth: true
            text: root.text
            wrapMode: Text.Wrap
            color: Appearance.colors.colOnSecondaryContainer
            opacity: root.enabled ? 1 : 0.4
        }
    }

    StyledSpinBox {
        id: spinBoxWidget
        Accessible.name: [root.text, root.suffix].join(" ").trim()
        onValueModified: root.valueModified()
        Layout.fillWidth: false
        // `value` forwards through the alias on root; binding it to root.value
        // here as well made the property depend on itself — a binding-loop
        // warning at every creation until a page's assignment overwrote it.
    }
    StyledText {
        visible: root.suffix.length > 0
        text: root.suffix
        color: Impulse.muted
        opacity: root.enabled ? 1 : 0.4
    }
}
