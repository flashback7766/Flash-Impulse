pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import "../../../../services/ai/providerProfiles.js" as Profiles

ColumnLayout {
    id: root
    signal configure(var profile)
    spacing: Impulse.gap
    readonly property var items: {
        const saved = [...Ai.catalog.profiles].filter(p => Profiles.validUrl(p.baseUrl, Ai.catalog.policy))
        const rest = Ai.catalog.presets.filter(p => !saved.some(item => item.id === p.id))
        return saved.concat(rest)
    }
    ImpulseText {
        Layout.fillWidth: true
        Layout.leftMargin: Impulse.tightGap
        Layout.rightMargin: Impulse.tightGap
        text: Ai.catalog.policy === 2 ? Translation.tr("Only local connections are enabled")
            : Translation.tr("Choose a service or connect your own server.")
        wrapMode: Text.Wrap
        color: Impulse.muted
        font.pixelSize: 13
    }
    StyledListView {
        id: list
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 0
        model: root.items
        spacing: Impulse.tightGap
        edgeColor: Impulse.base
        animateAppearance: false
        clip: true
        delegate: ImpulseButton {
            id: option
            required property var modelData
            readonly property var preset: Profiles.matchesPreset(modelData) ? Profiles.preset(modelData.id) : null
            readonly property bool hasKey: !!Ai.apiKeys[Ai.catalog.keyId(modelData)]
            readonly property bool connected: modelData.models?.length > 0 || hasKey
            width: list.width - Impulse.gap
            implicitHeight: 64
            colBackground: connected ? Impulse.card : "transparent"
            colBackgroundHover: Impulse.raised
            Accessible.name: modelData.name
            onClicked: root.configure(modelData)
            contentItem: RowLayout {
                spacing: Impulse.controlInset
                Item {
                    Layout.leftMargin: Impulse.controlInset
                    implicitWidth: 24
                    implicitHeight: 24
                    CustomIcon {
                        anchors.fill: parent
                        source: option.preset?.icon || ""
                        visible: !!source
                        colorize: true
                        color: option.connected ? Impulse.accent : Impulse.ink
                    }
                    MaterialSymbol {
                        anchors.centerIn: parent
                        visible: !option.preset?.icon
                        text: option.preset?.symbol || (Profiles.isLocal(option.modelData.baseUrl) ? "developer_board" : "dns")
                        color: option.connected ? Impulse.accent : Impulse.ink
                        iconSize: 22
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: Impulse.textGap
                    ImpulseText {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: option.modelData.name
                        weight: 650
                        font.pixelSize: 15
                    }
                    ImpulseText {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: option.modelData.baseUrl.replace(/^https?:\/\//i, "")
                        color: Impulse.muted
                        font.pixelSize: 12
                        elide: Text.ElideMiddle
                    }
                }
                ImpulseText {
                    visible: !!option.modelData.models?.length
                    color: Impulse.accent
                    text: String(option.modelData.models?.length ?? "")
                    font.pixelSize: 13
                }
                MaterialSymbol {
                    Layout.rightMargin: Impulse.controlInset
                    text: option.connected ? "tune" : "chevron_right"
                    color: Impulse.muted
                    iconSize: 19
                }
            }
        }
    }
    ChatAction {
        Layout.fillWidth: true
        label: Translation.tr("Custom provider")
        symbol: "add"
        primary: true
        onClicked: root.configure(Ai.catalog.newProfile())
    }
}
