pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.common.widgets

ImpulseButton {
    id: root
    required property string modelId
    readonly property var entry: Ai.models[modelId] ?? null
    readonly property bool current: Ai.currentModelId === modelId
    readonly property bool favourite: Ai.isFavouriteModel(modelId)
    readonly property bool ready: Ai.catalog.ready(entry)
    signal chosen()
    signal details()
    implicitHeight: 62
    toggled: current
    Accessible.name: (entry?.name || modelId) + " · " + (entry?.providerName || "")
    colBackground: highlighted ? Impulse.surface : "transparent"
    colBackgroundHover: Impulse.raised
    onClicked: root.chosen()
    contentItem: RowLayout {
        spacing: Impulse.tightGap
        Item {
            Layout.leftMargin: Impulse.controlInset
            Layout.rightMargin: Impulse.iconGap
            implicitWidth: 21
            implicitHeight: 21
            CustomIcon {
                anchors.fill: parent
                visible: !!source
                source: root.entry?.icon ?? ""
                colorize: true
                color: root.current ? Impulse.accent : Impulse.ink
            }
            MaterialSymbol {
                anchors.centerIn: parent
                visible: !root.entry?.icon
                text: "neurology"
                iconSize: 20
                color: Impulse.muted
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            spacing: Impulse.textGap
            RowLayout {
                Layout.fillWidth: true
                spacing: Impulse.tightGap
                ImpulseText {
                    id: label
                    Layout.minimumWidth: 0
                    text: root.entry?.name ?? ""
                    color: root.current ? Impulse.accent : Impulse.ink
                    weight: 650
                    font.pixelSize: 15
                }
                MaterialSymbol {
                    visible: root.current || !root.ready
                    iconSize: 15
                    color: root.entry?.invalid ? Impulse.danger : root.current ? Impulse.accent : Impulse.muted
                    text: root.entry?.invalid ? "warning" : !root.ready ? "key" : "check"
                    animateChange: true
                }
                Item { Layout.fillWidth: true }
            }
            ImpulseText {
                id: rawId
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: root.entry?.model ?? ""
                font.pixelSize: 12
                elide: Text.ElideMiddle
                color: Impulse.muted
            }
        }
        ChatIcon {
            size: Impulse.controlHeight
            symbol: root.favourite ? "star" : "star_outline"
            hint: root.favourite ? Translation.tr("Remove from favourites") : Translation.tr("Add to favourites")
            ink: root.favourite || hovered ? Impulse.accent : Impulse.muted
            onClicked: Ai.toggleFavouriteModel(root.modelId)
        }
        ChatIcon {
            size: Impulse.controlHeight
            Layout.rightMargin: Impulse.tightGap
            symbol: "more_horiz"
            hint: Translation.tr("Model details")
            ink: hovered ? Impulse.accent : Impulse.muted
            onClicked: root.details()
        }
    }
    StyledToolTip {
        text: (label.truncated || rawId.truncated) ? (label.text + "\n" + rawId.text) : ""
    }
}
