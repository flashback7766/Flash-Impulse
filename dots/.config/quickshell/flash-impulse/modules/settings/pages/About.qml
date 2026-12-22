pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets

ContentPage {
    id: root
    forceWidth: true
    readonly property string repo: "https://github.com/flashback7766/Flash-Impulse"

    component LinkButton: ImpulseButton {
        id: link
        required property string label
        required property string url
        required property string glyph
        visible: /^https?:\/\//.test(url)
        implicitWidth: row.implicitWidth + Impulse.controlInset * 2
        implicitHeight: Impulse.controlHeight
        Accessible.name: label
        onClicked: Qt.openUrlExternally(url)
        contentItem: Row {
            id: row
            spacing: Impulse.gap
            MaterialSymbol {
                anchors.verticalCenter: parent.verticalCenter
                text: link.glyph
                iconSize: 17
                color: link.hovered ? Impulse.accent : Impulse.muted
            }
            ImpulseText {
                anchors.verticalCenter: parent.verticalCenter
                text: link.label
            }
        }
        StyledToolTip { text: link.url }
    }

    component Identity: ColumnLayout {
        id: identity
        property bool project: false
        required property string title
        required property string url
        Layout.fillWidth: true
        spacing: Impulse.sectionGap
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 10
            Layout.topMargin: 6
            spacing: Impulse.sectionGap
            Item {
                implicitWidth: 52
                implicitHeight: 52
                ImpulseMark {
                    visible: identity.project
                    anchors.centerIn: parent
                    scale: 2.1
                }
                CustomIcon {
                    visible: !identity.project
                    anchors.fill: parent
                    colorize: true
                    color: Impulse.blue
                    source: SystemInfo.distroIcon + ".svg"
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: Impulse.tightGap
                ImpulseText {
                    Layout.fillWidth: true
                    font.pixelSize: 22
                    weight: 670
                    text: identity.title
                }
                ImpulseText {
                    Layout.fillWidth: true
                    visible: text.length > 0
                    text: identity.url
                    color: Impulse.blue
                    font.underline: pointer.hovered
                    HoverHandler { id: pointer; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: Qt.openUrlExternally(identity.url) }
                }
                ImpulseText {
                    Layout.fillWidth: true
                    visible: identity.project
                    color: Impulse.muted
                    font.pixelSize: 13
                    text: Translation.tr("Forked from end-4/dots-hyprland")
                }
            }
        }
        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Impulse.line }
    }

    ContentSection {
        icon: "bolt"
        title: Translation.tr("Desktop")
        Identity { project: true; title: "Flash-Impulse"; url: root.repo }
        Flow {
            Layout.fillWidth: true
            spacing: Impulse.tightGap
            LinkButton { glyph: "auto_stories"; label: Translation.tr("Documentation"); url: Translation.handbookUrl }
            LinkButton { glyph: "bug_report"; label: Translation.tr("Issues"); url: root.repo + "/issues" }
            LinkButton { glyph: "code"; label: Translation.tr("Source"); url: root.repo }
        }
    }

    ContentSection {
        icon: "computer"
        title: Translation.tr("Distro")
        Identity { title: SystemInfo.distroName; url: SystemInfo.homeUrl }
        Flow {
            Layout.fillWidth: true
            spacing: Impulse.tightGap
            LinkButton { glyph: "auto_stories"; label: Translation.tr("Documentation"); url: SystemInfo.documentationUrl }
            LinkButton { glyph: "support"; label: Translation.tr("Help & Support"); url: SystemInfo.supportUrl }
            LinkButton { glyph: "bug_report"; label: Translation.tr("Report a Bug"); url: SystemInfo.bugReportUrl }
            LinkButton { glyph: "policy"; label: Translation.tr("Privacy Policy"); url: SystemInfo.privacyPolicyUrl }
        }
    }
}
