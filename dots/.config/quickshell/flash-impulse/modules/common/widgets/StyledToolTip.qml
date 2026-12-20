import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ToolTip {
    id: root
    property bool extraVisibleCondition: true
    property bool alternativeVisibleCondition: false

    readonly property bool internalVisibleCondition: (extraVisibleCondition && (parent?.hovered ?? parent?.containsMouse ?? true)) || alternativeVisibleCondition
    verticalPadding: Impulse.iconGap
    horizontalPadding: Impulse.controlInset
    background: null
    font {
        family: Appearance.font.family.main
        variableAxes: Appearance.font.variableAxes.main
        pixelSize: Appearance?.font.pixelSize.smaller ?? 14
        hintingPreference: Font.PreferNoHinting // Prevent shaky text
    }

    delay: 360
    visible: !!parent?.visible && text.length > 0 && internalVisibleCondition
    
    contentItem: StyledToolTipContent {
        id: contentItem
        font: root.font
        text: root.text
        shown: root.visible
        horizontalPadding: root.horizontalPadding
        verticalPadding: root.verticalPadding
    }
}
