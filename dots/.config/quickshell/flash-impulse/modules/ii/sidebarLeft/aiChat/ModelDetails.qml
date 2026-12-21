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
    required property string modelId
    readonly property var entry: Ai.models[modelId] ?? null
    readonly property var provider: Ai.catalog.profile(entry?.providerId ?? "")
    readonly property string heading: Translation.tr("Model details")
    readonly property bool legacy: entry?.source === "extra"
    readonly property bool changed: legacy && (url.text.trim() !== entry?.endpoint || raw.text.trim() !== entry?.model)
    property bool armed: false
    property string effort: entry?.effort || ""
    readonly property var levels: entry?.efforts?.length ? ["", ...entry.efforts] : []
    property string problem: ""
    signal dismissed()
    signal configure(var profile, string raw)
    spacing: Impulse.gap

    function focusPage() { label.forceActiveFocus() }
    function save() {
        if (!entry || !Ai.canSwitchChat) return
        if (changed) {
            if (!Ai.catalog.updateExtra(entry.extraIndex, raw.text.trim(), url.text.trim(), label.text)) {
                problem = Translation.tr("Check the server address and model ID")
                return
            }
        } else if (!Ai.catalog.rename(modelId, label.text, effort)) {
            problem = Translation.tr("Add an API key before changing this setting.")
            return
        }
        if (secret.text.trim() && entry?.key_id) Ai.setProviderKey(entry.key_id, secret.text.trim())
        dismissed()
    }
    Flickable {
        id: view
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 0
        clip: true
        contentWidth: width
        contentHeight: form.implicitHeight + Impulse.gap
        boundsBehavior: Flickable.StopAtBounds
        ScrollInput { view: view }
        ScrollEdgeFade { target: view; color: Impulse.base }
        ScrollBar.vertical: StyledScrollBar {}
        ColumnLayout {
            id: form
            width: view.width - Impulse.gap
            spacing: Impulse.gap
            ImpulseText {
                Layout.fillWidth: true
                font.pixelSize: 13
                color: Impulse.muted
                text: root.entry?.providerName ?? ""
            }
            ImpulseText {
                Layout.fillWidth: true
                weight: 670
                font.pixelSize: 20
                wrapMode: Text.Wrap
                text: label.text.trim() || (root.changed ? Ai.catalog.pretty(raw.text) : root.entry?.automaticName ?? "")
                animateChange: !label.activeFocus
            }
            ImpulseText {
                Layout.topMargin: Impulse.cardInset
                weight: 620
                text: Translation.tr("Display name")
            }
            ChatField {
                id: label
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                placeholderText: root.entry?.automaticName || Translation.tr("Automatic")
                text: Ai.catalog.aliasFor(root.modelId)
                onAccepted: root.save()
            }
            ImpulseText {
                Layout.fillWidth: true
                font.pixelSize: 12
                color: Impulse.muted
                text: Translation.tr("Leave empty to use the automatic name.")
                wrapMode: Text.Wrap
            }
            ImpulseText { Layout.topMargin: Impulse.gap; text: Translation.tr("API model ID"); weight: 620 }
            RowLayout {
                Layout.fillWidth: true
                spacing: Impulse.tightGap
                ChatField {
                    id: raw
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: root.entry?.model ?? ""
                    readOnly: !root.legacy
                    placeholderText: Translation.tr("API model ID")
                    invalid: !Profiles.validModel(text)
                }
                ChatIcon {
                    symbol: copied.running ? "check" : "content_copy"
                    hint: Translation.tr("Copy model ID")
                    onClicked: { Quickshell.clipboardText = raw.text; copied.restart() }
                    Timer { id: copied; interval: 1200 }
                }
            }
            ImpulseText {
                Layout.fillWidth: true
                color: Impulse.muted
                font.pixelSize: 13
                visible: !!root.entry?.contextKnown
                text: Translation.tr("%1 tokens").arg(String(root.entry?.contextWindow ?? 0).replace(/\B(?=(\d{3})+(?!\d))/g, "\u202f"))
            }
            ImpulseText {
                Layout.topMargin: Impulse.gap
                visible: root.levels.length > 0
                text: Translation.tr("Reasoning effort")
                weight: 620
            }
            GridLayout {
                Layout.fillWidth: true
                visible: root.levels.length > 0
                columns: Math.max(1, Math.min(root.levels.length, form.width >= 365 ? 4 : 3))
                columnSpacing: Impulse.tightGap
                rowSpacing: Impulse.tightGap
                uniformCellWidths: true
                Repeater {
                    model: root.levels
                    delegate: ChatAction {
                        required property string modelData
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        label: modelData ? modelData.charAt(0).toUpperCase() + modelData.slice(1) : Translation.tr("Auto")
                        toggled: root.effort === modelData
                        onClicked: root.effort = modelData
                    }
                }
            }
            ImpulseText {
                Layout.topMargin: Impulse.gap
                visible: !!root.entry?.endpoint
                text: Translation.tr("Endpoint")
                weight: 620
            }
            ChatField {
                id: url
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                visible: !!root.entry?.endpoint || root.legacy
                text: root.entry?.endpoint ?? ""
                placeholderText: Translation.tr("Endpoint")
                readOnly: !root.legacy || root.entry?.requires_key === true
                invalid: visible && !Profiles.validUrl(text.trim(), Ai.catalog.policy)
            }
            ChatField {
                id: secret
                visible: !!root.entry?.requires_key && !!root.entry?.key_id && !root.provider
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                echoMode: TextInput.Password
                inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                placeholderText: Translation.tr("API key")
            }
            ChatAction {
                Layout.fillWidth: true
                Layout.topMargin: Impulse.gap
                visible: !!root.provider
                symbol: "tune"
                label: Translation.tr("Configure provider")
                onClicked: root.configure(root.provider, raw.text)
            }
            ChatAction {
                Layout.fillWidth: true
                enabled: Ai.canSwitchChat
                visible: Ai.isRemovableModel(root.modelId)
                danger: true
                flat: !root.armed
                symbol: root.armed ? "delete_forever" : "delete"
                label: root.armed ? Translation.tr("Click again to delete") : Translation.tr("Remove model")
                onClicked: {
                    if (!root.armed) { root.armed = true; disarm.restart(); return }
                    Ai.removeModel(root.modelId)
                    root.dismissed()
                }
                Timer { id: disarm; interval: 2400; onTriggered: root.armed = false }
            }
        }
    }
    ImpulseText {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: root.problem
        color: Impulse.danger
        visible: !!text
    }
    ChatAction {
        Layout.fillWidth: true
        enabled: Ai.canSwitchChat && !!root.entry && !url.invalid && !raw.invalid
        primary: true
        label: Translation.tr("Save")
        symbol: "check"
        onClicked: root.save()
    }
}
