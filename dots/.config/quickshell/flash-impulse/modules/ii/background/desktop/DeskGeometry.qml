pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import qs.services

ColumnLayout {
    id: root
    required property var board
    readonly property var box: board.selectedBox ?? ({x: 0, y: 0, w: 0, h: 0})
    readonly property var spec: board.catalog[board.selected]
    spacing: Impulse.gap

    function change(field, amount) {
        if (!board.selected) return
        const next = Object.assign({}, box, {[field]: amount})
        board.place(board.selected, Math.min(next.x, board.usableWidth - next.w),
            Math.min(next.y, board.usableHeight - next.h), next.w, next.h)
    }

    component Dimension: RowLayout {
        id: input
        required property string field
        required property string label
        required property int maximum
        property int minimum: 0
        Layout.fillWidth: true
        Layout.leftMargin: Impulse.controlInset
        spacing: Impulse.gap
        ImpulseText {
            Layout.preferredWidth: root.width < 385 ? 60 : 110
            text: input.label
            font.pixelSize: 13
        }
        StyledSlider {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            from: Math.min(input.minimum, input.maximum)
            to: input.maximum
            stepSize: 1
            snapMode: StyledSlider.SnapAlways
            enabled: from < to
            value: root.box[input.field]
            usePercentTooltip: false
            Accessible.name: input.label
            onMoved: root.change(input.field, Math.round(value))
        }
        StyledSpinBox {
            from: Math.min(input.minimum, input.maximum)
            to: input.maximum
            value: root.box[input.field]
            Accessible.name: input.label
            onValueModified: root.change(input.field, value)
        }
    }
    Dimension { field: "w"; label: Translation.tr("Width"); minimum: root.spec?.minW ?? 0; maximum: root.board.usableWidth }
    Dimension { field: "h"; label: Translation.tr("Height"); minimum: root.spec?.minH ?? 0; maximum: root.board.usableHeight }
    Dimension { field: "x"; label: "X"; maximum: Math.max(0, root.board.usableWidth - root.box.w) }
    Dimension { field: "y"; label: "Y"; maximum: Math.max(0, root.board.usableHeight - root.box.h) }
}
