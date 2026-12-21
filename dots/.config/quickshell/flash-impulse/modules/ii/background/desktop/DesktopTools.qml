pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import qs.services

Rectangle {
    id: tools
    required property var target
    property bool expanded: true
    implicitWidth: Math.min(520, target.width - 2 * Impulse.panelInset)
    implicitHeight: layout.implicitHeight + 2 * Impulse.gap
    color: Impulse.base
    radius: Impulse.panelRadius
    opacity: 0
    Component.onCompleted: opacity = 1
    Behavior on opacity { ImpulseMove { time: 165 } }

    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
    component Action: ImpulseButton {
        id: action
        property string label: ""
        property string symbol: ""
        property bool primary: false
        Accessible.name: label
        implicitWidth: inner.implicitWidth + 2 * Impulse.controlInset
        implicitHeight: Impulse.rowHeight
        colBackground: primary ? Impulse.warm : "transparent"
        colBackgroundHover: primary ? Qt.lighter(Impulse.warm, 1.06) : Impulse.raised
        RowLayout {
            id: inner
            anchors.centerIn: parent
            width: Math.min(implicitWidth, parent.width - Impulse.gap)
            spacing: Impulse.iconGap
            MaterialSymbol {
                visible: !!action.symbol
                text: action.symbol
                color: action.primary ? Impulse.warmInk : action.toggled ? Impulse.accent : Impulse.ink
                iconSize: 18
            }
            ImpulseText {
                visible: !!action.label
                Layout.fillWidth: true
                text: action.label
                weight: 590
                font.pixelSize: 13
                color: action.primary ? Impulse.warmInk : action.toggled ? Impulse.accent : Impulse.ink
            }
        }
    }
    ColumnLayout {
        id: layout
        anchors.centerIn: parent
        width: parent.width - Impulse.panelInset
        spacing: Impulse.gap
        ColumnLayout {
            visible: tools.expanded
            Layout.fillWidth: true
            spacing: Impulse.gap
            RowLayout {
                Layout.fillWidth: true
                Layout.margins: Impulse.tightGap
                ImpulseText {
                    Layout.fillWidth: true
                    text: Translation.tr("Desktop widgets")
                    weight: 680
                    font.pixelSize: 17
                }
                ImpulseText { text: tools.target.output; color: Impulse.muted; font.pixelSize: 12 }
            }
            GridLayout {
                columns: tools.width < 420 ? 2 : 4
                uniformCellWidths: true
                Layout.fillWidth: true
                columnSpacing: Impulse.tightGap
                rowSpacing: Impulse.tightGap
                Repeater {
                    model: tools.target.presets
                    delegate: Action {
                        required property var modelData
                        required property int index
                        Layout.fillWidth: true
                        label: modelData.title
                        colBackground: Impulse.card
                        onClicked: tools.target.draft = tools.target.preset(index)
                    }
                }
            }
            GridLayout {
                Layout.fillWidth: true
                columns: 2
                uniformCellWidths: true
                columnSpacing: Impulse.tightGap
                rowSpacing: Impulse.tightGap
                Repeater {
                    model: Object.keys(tools.target.catalog)
                    delegate: Action {
                        required property string modelData
                        readonly property var spec: tools.target.catalog[modelData]
                        Layout.fillWidth: true
                        symbol: spec.icon
                        label: toggled && tools.target.backdrop < (spec.minOpacity ?? 0)
                            ? spec.title + " · " + spec.minOpacity + "%" : spec.title
                        toggled: !!tools.target.draft[modelData]
                        enabled: !(modelData === "clock" && tools.target.legacyClock || modelData === "weather" && tools.target.legacyWeather)
                        onClicked: tools.target.toggle(modelData)
                    }
                }

            }
            ImpulseText {
                visible: tools.target.legacyClock || tools.target.legacyWeather
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                font.pixelSize: 12
                text: Translation.tr("Existing clock or weather widgets are managed in Settings.")
                color: Impulse.muted
            }
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Impulse.gap
                Layout.rightMargin: Impulse.gap
                spacing: Impulse.groupGap
                Action {
                    Layout.preferredWidth: implicitWidth
                    label: Translation.tr("Snap to grid")
                    symbol: "grid_4x4"
                    toggled: tools.target.snap
                    onClicked: tools.target.snap = !tools.target.snap
                }
                ImpulseText { text: Translation.tr("Card opacity"); color: Impulse.muted; font.pixelSize: 13 }
                StyledSlider {
                    Layout.fillWidth: true
                    from: 0; to: 100; stepSize: 5
                    value: tools.target.backdrop
                    onMoved: tools.target.backdrop = Math.round(value)
                }
                ImpulseText { text: tools.target.backdrop + "%"; font.pixelSize: 13; Layout.minimumWidth: 40 }
            }
            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Impulse.line }
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: Impulse.tightGap
            Action {
                label: tools.width >= 390 ? Translation.tr("Widgets") : ""
                symbol: tools.expanded ? "expand_more" : "widgets"
                onClicked: tools.expanded = !tools.expanded
            }
            Action {
                symbol: tools.target.toolsAbove ? "vertical_align_bottom" : "vertical_align_top"
                Accessible.name: Translation.tr("Move toolbar")
                onClicked: tools.target.toolsAbove = !tools.target.toolsAbove
            }
            Item { Layout.fillWidth: true }
            Action { label: Translation.tr("Cancel"); onClicked: tools.target.finish(false) }
            Action { label: Translation.tr("Done"); primary: true; onClicked: tools.target.finish(true) }
        }
    }
}
