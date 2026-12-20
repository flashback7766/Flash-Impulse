import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import qs.services

GridLayout {
    Layout.fillWidth: true
    columns: width < 710 ? 1 : 2
    columnSpacing: Impulse.pageInset
    rowSpacing: Impulse.groupGap
    ColumnLayout {
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        spacing: Impulse.gap
        ImpulseText { text: Translation.tr("Position"); color: Impulse.muted; font.pixelSize: 13 }
        ConfigSelectionArray {
            currentValue: (Config.options.bar.bottom ? 1 : 0) | (Config.options.bar.vertical ? 2 : 0)
            onSelected: value => {
                Config.options.bar.bottom = (value & 1) !== 0
                Config.options.bar.vertical = (value & 2) !== 0
            }
            options: [
                {displayName: Translation.tr("Top"), icon: "arrow_upward", value: 0},
                {displayName: Translation.tr("Left"), icon: "arrow_back", value: 2},
                {displayName: Translation.tr("Bottom"), icon: "arrow_downward", value: 1},
                {displayName: Translation.tr("Right"), icon: "arrow_forward", value: 3}
            ]
        }
    }
    ColumnLayout {
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        spacing: Impulse.gap
        ImpulseText { text: Config.options.bar.vertical ? Translation.tr("Corner style") : Translation.tr("Horizontal bar"); color: Impulse.muted; font.pixelSize: 13 }
        ConfigSelectionArray {
            visible: Config.options.bar.vertical
            currentValue: Config.options.bar.cornerStyle
            onSelected: value => Config.options.bar.cornerStyle = value
            options: [
                {displayName: Translation.tr("Hug"), value: 0},
                {displayName: Translation.tr("Float"), value: 1},
                {displayName: Translation.tr("Rect"), value: 2}
            ]
        }
        ConfigSelectionArray {
            visible: !Config.options.bar.vertical
            currentValue: Config.options.bar.layout
            onSelected: value => Config.options.bar.layout = value
            options: [
                {displayName: Translation.tr("Floating islands"), value: "floating"},
                {displayName: Translation.tr("Continuous"), value: "unified"},
                {displayName: Translation.tr("Classic"), value: "classic"}
            ]
        }
    }
}
