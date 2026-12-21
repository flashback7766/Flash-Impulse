pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import qs.services
import "styles.js" as Styles

Rectangle {
    id: tools
    required property var target
    required property real availableHeight
    property bool expanded: true
    readonly property string selected: target.selected
    readonly property var spec: target.catalog[selected]
    readonly property int opacityValue: target.opacityFor(selected)
    property int tab: 0
    readonly property var sections: Styles.sections(selected)
    readonly property var options: target.styles[selected] ?? ({})
    function shown(name) {
        switch (name) {
        case "timePattern": return options.timeMode === 3
        case "datePattern": return options.dateMode === 3
        case "seconds": return options.timeMode !== 3
        case "dateFont":
        case "dateSize": return options.dateMode !== 4
        case "icon": return selected !== "battery" || !options.gauge
        default: return true
        }
    }
    implicitWidth: Math.min(520, target.width - 2 * Impulse.panelInset)
    implicitHeight: layout.implicitHeight + 2 * Impulse.gap
    color: Impulse.base
    radius: Impulse.panelRadius
    opacity: 0
    Component.onCompleted: opacity = 1
    Behavior on opacity { ImpulseMove { time: 165 } }
    onSelectedChanged: {
        tab = 0
        if (scroll) scroll.contentY = 0
    }
    onTabChanged: scroll.contentY = 0

    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
    component Action: ImpulseButton {
        id: action
        property string label: ""
        property string symbol: ""
        property string hint: ""
        property bool primary: false
        property bool leading: false
        Accessible.name: hint || label
        implicitWidth: Math.max(Impulse.rowHeight, inner.implicitWidth + 2 * Impulse.controlInset)
        implicitHeight: Impulse.rowHeight
        colBackground: primary ? Impulse.warm : "transparent"
        colBackgroundHover: primary ? Qt.lighter(Impulse.warm, 1.06) : Impulse.raised
        RowLayout {
            id: inner
            anchors.centerIn: parent
            width: action.leading ? parent.width - 2 * Impulse.controlInset : Math.min(implicitWidth, parent.width - Impulse.gap)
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
        StyledToolTip { text: action.hint }
    }

    ColumnLayout {
        id: layout
        anchors.centerIn: parent
        width: parent.width - 2 * Impulse.gap
        spacing: Impulse.gap
        StyledFlickable {
            id: scroll
            Layout.fillWidth: true
            readonly property real limit: Math.max(0, tools.availableHeight - footer.implicitHeight - 3 * Impulse.gap - (tools.selected ? Impulse.rowHeight + Impulse.gap : 0))
            Layout.preferredHeight: tools.expanded ? Math.min(contentHeight, limit) : 0
            visible: tools.expanded
            enabled: tools.expanded
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height + 1
            contentHeight: content.implicitHeight
            contentWidth: width
            flickableDirection: Flickable.VerticalFlick
            ColumnLayout {
                id: content
                width: scroll.width
                spacing: Impulse.gap
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Impulse.gap
                    Action {
                        visible: !!tools.selected
                        symbol: "arrow_back"
                        hint: Translation.tr("Back")
                        onClicked: tools.target.selected = ""
                    }
                    ImpulseText {
                        Layout.fillWidth: true
                        Layout.leftMargin: tools.selected ? 0 : Impulse.tightGap
                        text: tools.spec?.title ?? Translation.tr("Desktop widgets")
                        weight: 680
                        font.pixelSize: 17
                    }
                    ImpulseText {
                        visible: tools.width >= 440
                        Layout.maximumWidth: 110
                        Layout.rightMargin: Impulse.tightGap
                        text: tools.target.output
                        color: Impulse.muted
                        font.pixelSize: 12
                    }
                    Action {
                        visible: !!tools.selected
                        enabled: !!tools.target.styles[tools.selected]
                        symbol: "restart_alt"
                        label: tools.width >= 420 ? Translation.tr("Reset widget") : ""
                        hint: label ? "" : Translation.tr("Reset widget")
                        onClicked: tools.target.resetStyle()
                    }
                    Action {
                        visible: !tools.selected
                        label: tools.width >= 390 ? Translation.tr("Snap to grid") : ""
                        hint: label ? "" : Translation.tr("Snap to grid")
                        symbol: "grid_4x4"
                        toggled: tools.target.snap
                        onClicked: tools.target.snap = !tools.target.snap
                    }
                }
                ColumnLayout {
                    visible: !tools.selected
                    Layout.fillWidth: true
                    spacing: Impulse.gap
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
                        columns: tools.width < 340 ? 1 : 2
                        uniformCellWidths: true
                        columnSpacing: Impulse.tightGap
                        rowSpacing: Impulse.tightGap
                        Repeater {
                            model: Object.keys(tools.target.catalog)
                            delegate: RowLayout {
                                id: tile
                                required property string modelData
                                readonly property var spec: tools.target.catalog[modelData]
                                Layout.fillWidth: true
                                spacing: Impulse.textGap
                                enabled: !(modelData === "clock" && tools.target.legacyClock || modelData === "weather" && tools.target.legacyWeather)
                                Action {
                                    id: toggle
                                    Layout.fillWidth: true
                                    leading: true
                                    symbol: tile.spec.icon
                                    label: tile.spec.title
                                    toggled: !!tools.target.draft[tile.modelData]
                                    onClicked: tools.target.toggle(tile.modelData)
                                }
                                Action {
                                    visible: toggle.toggled && tile.enabled
                                    symbol: "tune"
                                    hint: Translation.tr("Customize %1").arg(tile.spec.title)
                                    toggled: !!tools.target.styles[tile.modelData]
                                    colBackground: Impulse.card
                                    onClicked: tools.target.customize(tile.modelData)
                                }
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
                    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Impulse.line }
                }
                Loader {
                    Layout.fillWidth: true
                    active: tools.tab === 3 && !!tools.selected
                    visible: active
                    sourceComponent: DeskGeometry { board: tools.target }
                }
                Repeater {
                    model: tools.sections[tools.tab] ?? []
                    delegate: DeskOption {
                        required property var modelData
                        board: tools.target
                        field: modelData
                        visible: tools.shown(modelData.name)
                    }
                }
                ImpulseText {
                    Layout.fillWidth: true
                    Layout.leftMargin: Impulse.controlInset
                    Layout.rightMargin: Impulse.controlInset
                    color: Impulse.muted
                    font.pixelSize: 12
                    wrapMode: Text.Wrap
                    visible: !!text
                    text: {
                        if (tools.tab === 2) {
                            if (tools.selected === "clock" && (tools.options.timeMode === 3 || tools.options.dateMode === 3))
                                return Translation.tr("Use hh:mm:ss for time or ddd, d MMM for the date.")
                            return Translation.tr("Some details appear only when there is room.")
                        }
                        if (tools.tab === 3) return Translation.tr("Positions are relative to the usable desktop area.")
                        if (tools.tab === 1) return tools.selected === "terminal" ? Translation.tr("Only monospaced fonts are listed.") : ""
                        if (!tools.target.canBlur) return Translation.tr("Blur is currently unavailable. Your settings will be saved.")
                        if (tools.opacityValue === 100) return Translation.tr("Lower the opacity to see the blur.")
                        if (!tools.selected) return Translation.tr("Select a widget to customize its background.")
                        if (tools.spec?.minOpacity) return Translation.tr("Minimum opacity for this widget is %1%.").arg(tools.spec.minOpacity)
                        return Translation.tr("Reset opacity or blur to use the shared value.")
                    }
                }
                Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Impulse.line }
            }
            ScrollEdgeFade { target: scroll; color: Impulse.base }
        }
        RowLayout {
            Layout.fillWidth: true
            visible: !!tools.selected && tools.expanded
            spacing: Impulse.tightGap
            Repeater {
                model: [Translation.tr("Surface"), Translation.tr("Text"), Translation.tr("Details"), Translation.tr("Size")]
                delegate: Action {
                    required property string modelData
                    required property int index
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    label: modelData
                    colBackground: Impulse.card
                    toggled: tools.tab === index
                    onClicked: tools.tab = index
                }
            }
        }
        RowLayout {
            id: footer
            Layout.fillWidth: true
            spacing: Impulse.tightGap
            Action {
                label: tools.width >= 390 ? Translation.tr("Widgets") : ""
                hint: label ? "" : Translation.tr("Widgets")
                symbol: tools.expanded ? "expand_more" : "widgets"
                onClicked: tools.expanded = !tools.expanded
            }
            Action {
                symbol: tools.target.toolsAbove ? "vertical_align_bottom" : "vertical_align_top"
                hint: Translation.tr("Move toolbar")
                onClicked: tools.target.toolsAbove = !tools.target.toolsAbove
            }
            Item { Layout.fillWidth: true }
            Action { label: Translation.tr("Cancel"); onClicked: tools.target.finish(false) }
            Action { label: Translation.tr("Done"); primary: true; onClicked: tools.target.finish(true) }
        }
    }
}
