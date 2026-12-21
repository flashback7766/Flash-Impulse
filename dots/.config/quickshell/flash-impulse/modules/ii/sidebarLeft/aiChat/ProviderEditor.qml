pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import "../../../../services/ai/providerProfiles.js" as Profiles
import Quickshell.Io

ColumnLayout {
    id: root
    required property var initial
    required property string preferredId
    property string format: initial.format
    property bool useKey: Profiles.needsKey(initial)
    readonly property bool go: Profiles.isGo({baseUrl: urlInput.text, format: root.format})
    readonly property bool auth: go || useKey
    property bool selecting: false
    property bool removing: false
    property bool advanced: !Profiles.matchesPreset(initial)
    property string error: ""
    property var job: null
    property bool truncated: false
    readonly property bool busy: !!job
    readonly property string heading: selecting ? Translation.tr("Choose models")
        : initial.name || Translation.tr("New provider")
    readonly property var profile: ({id: initial.id, name: nameInput.text.trim(), format,
        baseUrl: Profiles.baseUrl(urlInput.text, format), requiresKey: auth})
    readonly property bool valid: Profiles.validUrl(profile.baseUrl, Ai.catalog.policy)
    readonly property string slot: Ai.catalog.keyId(profile)
    readonly property bool stored: valid && Profiles.validKey(Ai.apiKeys[slot])
    readonly property string entered: keyInput.text.trim()
    readonly property bool hasKey: entered ? Profiles.validKey(entered) : stored
    readonly property bool canReplace: savedProfile && auth && !!entered && valid
        && slot === Ai.catalog.keyId(initial) && initial.models?.length > 0
    readonly property bool savedProfile: Ai.catalog.profiles.some(p => p.id === initial.id)
    readonly property bool canContinue: !!profile.name && valid && !busy
        && (!auth || hasKey)
    readonly property string link: Profiles.matchesPreset(profile) ? Profiles.preset(initial.id)?.link || "" : ""
    signal saved(string id)
    spacing: Impulse.gap

    Component.onCompleted: if (!Ai.apiKeysLoaded) KeyringStorage.fetchKeyringData()

    function focusPage() {
        if (selecting) choices.focusPage()
        else if (!nameInput.text) nameInput.forceActiveFocus()
        else if (auth && !stored) keyInput.forceActiveFocus()
        else root.forceActiveFocus()
    }
    function back() {
        if (busy) { cancelRequest(); return true }
        if (!selecting) return false
        selecting = false
        Qt.callLater(focusPage)
        return true
    }
    function selectModels(items, cut = false) {
        error = ""
        truncated = cut
        choices.prepare(items, initial.models || [], preferredId)
        selecting = true
        Qt.callLater(focusPage)
    }
    function cancelRequest() {
        const request = job
        job = null
        if (request) {
            request.running = false
            request.destroy()
        }
    }
    function fetch() {
        if (!canContinue) return
        error = ""
        const request = fetchJob.createObject(root)
        job = request
        request.running = true
    }
    function finish(text) {
        let result
        try { result = JSON.parse(text) } catch (e) { result = {} }
        if (result?.models?.length) {
            selectModels(result.models, !!result.truncated)
        } else if (result?.status === 401 || result?.status === 403) {
            error = Translation.tr("The provider rejected the key. Check it and try again.")
        } else if (result?.status) {
            error = Translation.tr("HTTP %1. Check the base URL or add a model manually.").arg(result.status)
        } else if (result?.error === "network" || result?.error === "timeout") {
            error = Translation.tr("Could not reach the server. Check the address and port.")
        } else {
            error = Translation.tr("No models returned. You can still enter a model ID.")
        }
    }
    Component {
        id: fetchJob
        Process {
            id: request
            command: ["python3", Quickshell.shellPath("scripts/ai/provider_catalog.py")]
            stdinEnabled: true
            onRunningChanged: if (running) {
                write(JSON.stringify({
                    format: root.format, baseUrl: root.profile.baseUrl,
                    key: root.auth ? (keyInput.text.trim() || Ai.apiKeys[root.slot] || "") : "",
                    localOnly: Ai.catalog.policy === 2
                }))
                stdinEnabled = false
            }
            stdout: StdioCollector {
                onStreamFinished: {
                    if (root.job !== request) return
                    root.job = null
                    request.destroy()
                    root.finish(text)
                }
            }
        }
    }
    Timer {
        running: root.busy
        interval: 22000
        onTriggered: {
            root.cancelRequest()
            root.error = Translation.tr("Could not reach the server. Check the address and port.")
        }
    }
    Timer { id: disarm; interval: 2800; onTriggered: root.removing = false }

    Item {
        Layout.fillHeight: true
        Layout.fillWidth: true
        Layout.minimumHeight: 0
        clip: true
        ColumnLayout {
            id: connection
            anchors.fill: parent
            spacing: Impulse.gap
            opacity: root.selecting ? 0 : 1
            enabled: !root.selecting
            visible: opacity > 0
            transform: Translate { x: -18 * (1 - connection.opacity) }
            Behavior on opacity { ImpulseMove { time: 160 } }
            Flickable {
                id: fields
                Layout.fillHeight: true
                Layout.fillWidth: true
                Layout.minimumHeight: 0
                contentWidth: width
                contentHeight: form.implicitHeight + Impulse.gap
                boundsBehavior: Flickable.StopAtBounds
                clip: true
                ScrollInput { view: fields }
                ScrollEdgeFade { target: fields; color: Impulse.base }
                ScrollBar.vertical: StyledScrollBar {}
                ColumnLayout {
                    id: form
                    width: fields.width - Impulse.gap
                    spacing: Impulse.gap
                    enabled: !root.busy
                    ImpulseText { text: Translation.tr("Provider name"); weight: 630 }
                    ChatField {
                        id: nameInput
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: root.initial.name
                        placeholderText: Translation.tr("My server")
                        onAccepted: if (root.advanced) urlInput.forceActiveFocus(); else if (root.auth) keyInput.forceActiveFocus(); else root.fetch()
                    }
                    ChatAction {
                        visible: Profiles.matchesPreset(root.initial)
                        Layout.fillWidth: true
                        flat: !root.advanced
                        label: root.advanced ? Translation.tr("Hide connection settings") : Translation.tr("Connection settings")
                        symbol: root.advanced ? "expand_less" : "expand_more"
                        onClicked: root.advanced = !root.advanced
                    }
                    ImpulseText {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        color: Impulse.muted
                        font.pixelSize: 13
                        visible: !root.advanced
                        text: root.profile.baseUrl + (Profiles.isGo(root.profile)
                            ? "\n" + Translation.tr("API format is selected for each model.") : "")
                    }
                    ImpulseText { visible: root.advanced; Layout.topMargin: Impulse.gap; text: Translation.tr("API format"); weight: 630 }
                    GridLayout {
                        visible: root.advanced
                        columns: root.width >= 395 ? 3 : 2
                        Layout.fillWidth: true
                        columnSpacing: Impulse.tightGap
                        rowSpacing: Impulse.tightGap
                        uniformCellWidths: true
                        Repeater {
                            model: ["openai", "responses", "anthropic", "gemini", "ollama"]
                            delegate: ChatAction {
                                required property string modelData
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                label: ({openai: "OpenAI", responses: "Responses", gemini: "Gemini", anthropic: "Anthropic", ollama: "Ollama"})[modelData]
                                toggled: root.format === modelData
                                onClicked: {
                                    if (root.format !== modelData) keyInput.clear()
                                    root.format = modelData
                                    root.error = ""
                                }
                            }
                        }
                    }
                    ImpulseText { visible: root.advanced; Layout.topMargin: Impulse.gap; text: Translation.tr("Base URL"); weight: 630 }
                    ChatField {
                        id: urlInput
                        visible: root.advanced
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: root.initial.baseUrl
                        placeholderText: "http://127.0.0.1:1234/v1"
                        invalid: !!text && !root.valid
                        onTextEdited: {
                            root.error = ""
                            if (keyInput.text) keyInput.clear()
                        }
                        onAccepted: if (root.auth) keyInput.forceActiveFocus(); else root.fetch()
                    }
                    ImpulseText {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        font.pixelSize: 12
                        wrapMode: Text.Wrap
                        visible: root.advanced
                        color: urlInput.invalid ? Impulse.danger : Impulse.muted
                        text: urlInput.invalid ? (Ai.catalog.policy === 2 ? Translation.tr("Only local connections are enabled")
                            : Translation.tr("Use an HTTP or HTTPS address without a key or query."))
                            : root.valid ? root.profile.baseUrl + (root.format === "ollama" ? "/api/tags" : "/models")
                            : Translation.tr("Include the API version, for example /v1.")
                    }
                    ImpulseText {
                        visible: root.go
                        text: Translation.tr("API key")
                        weight: 630
                    }
                    ImpulseButton {
                        id: authToggle
                        visible: !root.go
                        Layout.fillWidth: true
                        implicitHeight: Impulse.touchHeight
                        Accessible.role: Accessible.CheckBox
                        Accessible.checked: root.auth
                        Accessible.name: Translation.tr("Use API key")
                        onClicked: {
                            root.useKey = !root.useKey
                            root.error = ""
                            if (!root.auth) keyInput.clear()
                        }
                        contentItem: RowLayout {
                            ImpulseText {
                                Layout.fillWidth: true
                                text: authToggle.Accessible.name
                                weight: 630
                            }
                            ImpulseSwitchIndicator {
                                Layout.rightMargin: Impulse.gap
                                checked: root.auth
                                down: authToggle.down
                            }
                        }
                    }
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: keyColumn.implicitHeight * opacity
                        opacity: root.auth ? 1 : 0
                        visible: root.auth || opacity > 0
                        enabled: root.auth
                        clip: true
                        Behavior on opacity { ImpulseMove { time: 170 } }
                        ColumnLayout {
                            id: keyColumn
                            width: parent.width
                            spacing: Impulse.iconGap
                            ChatField {
                                id: keyInput
                                objectName: "providerKey"
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                echoMode: TextInput.Password
                                inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                                placeholderText: root.stored ? Translation.tr("Key set · type to replace") : Translation.tr("API key")
                                invalid: !!root.entered && !root.hasKey
                                onTextEdited: root.error = ""
                                onAccepted: root.fetch()
                            }
                            ImpulseText {
                                Layout.fillWidth: true
                                wrapMode: Text.Wrap
                                readonly property bool insecure: root.valid && !Profiles.isLocal(root.profile.baseUrl)
                                    && root.profile.baseUrl.startsWith("http:")
                                color: insecure || keyInput.invalid || !!KeyringStorage.problem ? Impulse.danger : Impulse.muted
                                font.pixelSize: 12
                                text: {
                                    if (keyInput.invalid) return Translation.tr("Check the key for line breaks or non-ASCII characters.")
                                    if (insecure) return Translation.tr("HTTP sends the key unencrypted. Use HTTPS for remote servers.")
                                    if (KeyringStorage.busy) return KeyringStorage.unsaved
                                        ? Translation.tr("Saving to the keyring…") : Translation.tr("Reading the keyring…")
                                    if (KeyringStorage.problem) return KeyringStorage.unsaved
                                        ? Translation.tr("Changes are only in memory. Retry to save them.")
                                        : Translation.tr("Keyring unavailable. You can still paste a key.")
                                    if (root.entered) return Translation.tr("Save the key or apply your model selection to keep it.")
                                    return root.stored ? Translation.tr("Saved in the system keyring.")
                                        : Translation.tr("Paste your API key to continue.")
                                }
                            }
                            ChatAction {
                                visible: !!KeyringStorage.problem
                                enabled: !KeyringStorage.busy
                                label: Translation.tr("Retry keyring")
                                symbol: "lock_open"
                                onClicked: KeyringStorage.fetchKeyringData(true)
                            }
                            ChatAction {
                                objectName: "replaceProviderKey"
                                visible: root.canReplace
                                enabled: root.canContinue
                                Layout.fillWidth: true
                                symbol: "key"
                                label: Translation.tr("Save key without changing models")
                                onClicked: {
                                    if (!Ai.setProviderKey(root.slot, root.entered)) return
                                    if (root.initial.requiresKey === false)
                                        Ai.catalog.save(root.profile, root.initial.models, "")
                                    keyInput.clear()
                                    root.error = ""
                                }
                            }
                            ChatAction {
                                visible: !!root.link
                                flat: true
                                symbol: "open_in_new"
                                label: Translation.tr("Get an API key")
                                onClicked: Qt.openUrlExternally(root.link)
                            }
                        }
                    }
                    ChatAction {
                        visible: root.savedProfile
                        Layout.fillWidth: true
                        Layout.topMargin: Impulse.cardInset
                        enabled: Ai.canSwitchChat
                        danger: true
                        flat: !root.removing
                        symbol: root.removing ? "delete_forever" : "delete"
                        label: root.removing ? Translation.tr("Click again to disconnect") : Translation.tr("Disconnect provider")
                        onClicked: {
                            if (!root.removing) { root.removing = true; disarm.restart(); return }
                            Ai.catalog.forget(root.initial.id)
                            root.saved("")
                        }
                    }
                }
            }
            ImpulseText {
                Layout.fillWidth: true
                visible: !!text
                color: Impulse.danger
                text: root.error || (!root.profile.name ? Translation.tr("Enter a provider name.")
                    : !root.valid ? (Ai.catalog.policy === 2 ? Translation.tr("Only local connections are enabled")
                        : Translation.tr("Check the base URL.")) : "")
                wrapMode: Text.Wrap
                font.pixelSize: 13
            }
            ChatAction {
                Layout.fillWidth: true
                objectName: "loadProviderModels"
                primary: !root.busy
                symbol: root.busy ? "close" : "sync"
                enabled: root.busy || root.canContinue
                label: root.busy ? Translation.tr("Loading models · cancel") : Translation.tr("Load models")
                onClicked: root.busy ? root.cancelRequest() : root.fetch()
            }
            ChatAction {
                Layout.fillWidth: true
                objectName: "editProviderModels"
                enabled: root.canContinue
                symbol: root.savedProfile ? "tune" : "edit"
                label: root.savedProfile ? Translation.tr("Edit selected models") : Translation.tr("Enter model ID manually")
                onClicked: root.selectModels([])
            }
        }
        ProviderModels {
            id: choices
            anchors.fill: parent
            enabled: root.selecting
            visible: opacity > 0
            opacity: root.selecting ? 1 : 0
            transform: Translate { x: 18 * (1 - choices.opacity) }
            Behavior on opacity { ImpulseMove { time: 165 } }
            providerName: root.profile.name
            go: Profiles.isGo(root.profile)
            cut: root.truncated
            onApply: rows => {
                const id = Ai.catalog.save(root.profile, rows, keyInput.text)
                if (!id) {
                    root.selecting = false
                    root.error = Translation.tr("Check the connection settings and model IDs.")
                    return
                }
                keyInput.clear()
                root.saved(id)
            }
        }
    }
}
