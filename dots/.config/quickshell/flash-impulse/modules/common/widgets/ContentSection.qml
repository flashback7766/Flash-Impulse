import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets

ColumnLayout {
    id: root
    property string title
    property string icon: ""
    property string description: ""
    readonly property bool settingsWindow: ["flashImpulseSettings", "flashImpulseWelcome"].includes(Window.window?.objectName)
    property real cardPadding: Impulse.cardInset
    // Off for sections whose only child already draws its own surface (a
    // preview, an image grid) — nesting a card in a card just adds a rim.
    property bool card: true
    default property alias contentData: sectionContent.data

    Layout.fillWidth: true
    spacing: Impulse.gap

    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: Impulse.tightGap
        spacing: Impulse.gap

        // Aligned to the centre of the *title line*, not to the top of the row
        // and not to the centre of the whole block. Top-aligning puts a 22px
        // glyph against a smaller cap height, so it reads as floating above the
        // words; centring the row drops it between the two lines when there is
        // a description. Matching the first line's box is what actually looks
        // level.
        Item {
            Layout.alignment: Qt.AlignTop
            implicitWidth: root.icon.length > 0 ? sectionIcon.implicitWidth : 0
            implicitHeight: sectionTitle.implicitHeight
            visible: root.icon.length > 0

            MaterialSymbol {
                id: sectionIcon
                anchors.centerIn: parent
                text: root.icon
                iconSize: 19
                fill: 0
                color: Impulse.accent
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: Impulse.tightGap
            StyledText {
                id: sectionTitle
                Layout.fillWidth: true
                text: root.title
                wrapMode: Text.Wrap
                font.pixelSize: Appearance.font.pixelSize.large
                font.weight: Font.DemiBold
                color: Impulse.ink
            }
            StyledText {
                Layout.fillWidth: true
                visible: root.description.length > 0
                text: root.description
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Impulse.muted
                wrapMode: Text.Wrap
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        radius: Impulse.cardRadius
        color: !root.card ? "transparent" : Impulse.card
        border.width: root.settingsWindow && root.card ? 1 : 0
        border.color: Impulse.line
        implicitHeight: sectionContent.implicitHeight + (root.card ? root.cardPadding * 2 : 0)

        ColumnLayout {
            id: sectionContent
            anchors {
                fill: parent
                margins: root.card ? root.cardPadding : 0
            }
            spacing: Impulse.iconGap
        }
    }
}
