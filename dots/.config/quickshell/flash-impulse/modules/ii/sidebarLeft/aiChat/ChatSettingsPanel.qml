pragma ComponentBehavior: Bound

import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell

/**
 * The settings you reach for mid-conversation, as a sheet over the chat.
 *
 * Everything here was previously a slash command and nothing else, which meant
 * the only way to discover any of it was to already know it existed. The rare
 * things — prompt editing, provider defaults — stay in the settings app.
 *
 * Keys are shown masked and only ever written to the system keyring; the panel
 * never renders one in full, because the chat it sits over is autosaved to a
 * plain file on disk.
 */
Item {
    id: root

    property bool shown: false
    signal providersRequested()
    signal requestClose

    function open() {
        root.shown = true;
    }

    function close() {
        root.shown = false;
        root.requestClose();
    }

    visible: root.shown || opacity > 0
    enabled: root.shown
    opacity: root.shown ? 1 : 0
    Behavior on opacity {
        ImpulseMove { time: 180 }
    }

    Connections {
        target: Ai
        function onSettingsRequested() {
            // Toggle: the same call that opened it should put it away again,
            // otherwise the only way out is the keyboard.
            if (root.shown) root.close();
            else root.open();
        }
    }

    Rectangle {
        id: panel
        anchors.fill: parent
        // Opaque for the same reason the history sheet is: the layer colours are
        // semi-transparent by design and this has to hide the conversation.
        color: Impulse.base
        radius: Impulse.panelRadius
        border.width: 1
        border.color: Impulse.line

        transform: Translate { y: 12 * (1 - root.opacity) }

        // hoverEnabled matters as much as the fill: without it this only swallows
        // clicks, and hover still reaches whatever's underneath — a control the
        // panel is covering keeps reporting itself hovered and its tooltip sits
        // there, floating over the panel that's supposed to be in front of it.
        MouseArea { anchors.fill: parent; hoverEnabled: true }

        // The sheet's body is built the first time it's opened rather than with the
        // sidebar. It is a lot of UI — every provider, every model, every persona —
        // for something most sessions never open, and it cost around 36 MB of the
        // sidebar's memory just sitting there hidden.
        Loader {
            id: contentLoader
            anchors.fill: parent
            anchors.margins: Impulse.panelInset
            active: root.shown || root.opacity > 0
            sourceComponent: ColumnLayout {
                spacing: Impulse.gap

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Impulse.gap

                    ImpulseText {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        font.pixelSize: 21
                        weight: 680
                        color: Impulse.ink
                        text: Translation.tr("Assistant settings")
                    }

                    ChatIcon {
                        symbol: "dns"
                        hint: Translation.tr("Providers")
                        onClicked: root.providersRequested()
                    }
                    ImpulseButton {
                        implicitWidth: 40
                        implicitHeight: 40
                        onClicked: root.close()
                        contentItem: MaterialSymbol {
                            horizontalAlignment: Text.AlignHCenter
                            text: "close"
                            iconSize: 22
                            color: Impulse.ink
                        }
                        StyledToolTip { text: Translation.tr("Close (Esc)") }
                    }
                }

                Flickable {
                    id: settingsScroll
                    ScrollEdgeFade { target: settingsScroll; color: Impulse.base }
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    contentWidth: width
                    contentHeight: settingsColumn.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds

                    ScrollBar.vertical: ScrollBar {
                        policy: ScrollBar.AsNeeded
                        contentItem: Rectangle {
                            implicitWidth: 5
                            radius: width / 2
                            color: Impulse.raised
                        }
                    }

                    ColumnLayout {
                        id: settingsColumn
                        width: parent.width
                        spacing: Impulse.iconGap

                        // ---- What it may do without asking ------------------------

                        SectionLabel { text: Translation.tr("Permission") }

                        Repeater {
                            model: Ai.permissionModes

                            delegate: Rectangle {
                                id: modeRow
                                required property var modelData
                                readonly property bool active: modeRow.modelData.id === Ai.permissionMode

                                Layout.fillWidth: true
                                implicitHeight: modeColumn.implicitHeight + 2 * Impulse.controlInset
                                radius: Impulse.controlRadius
                                color: modeRow.active ? Impulse.warmTint
                                    : modeArea.containsMouse ? Impulse.surface
                                    : "transparent"
                                border.width: modeRow.active ? 1 : 0
                                border.color: Qt.alpha(Impulse.warm, 0.45)

                                Behavior on color {
                                    ColorAnimation { duration: Impulse.ms(145) }
                                }

                                scale: modeArea.pressed ? 0.985 : 1
                                Behavior on scale {
                                    ImpulseMove { time: 100 }
                                }

                                MouseArea {
                                    id: modeArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Ai.setPermissionMode(modeRow.modelData.id)
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: Impulse.controlInset
                                    anchors.rightMargin: Impulse.controlInset
                                    anchors.topMargin: Impulse.controlInset
                                    anchors.bottomMargin: Impulse.controlInset
                                    spacing: Impulse.gap

                                    MaterialSymbol {
                                        Layout.alignment: Qt.AlignVCenter
                                        iconSize: 18
                                        color: modeRow.modelData.id === "yolo" ? Appearance.colors.colError
                                            : modeRow.active ? Impulse.accent
                                            : Impulse.muted
                                        text: modeRow.modelData.icon
                                    }

                                    ColumnLayout {
                                        id: modeColumn
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        spacing: Impulse.textGap

                                        ImpulseText {
                                            Layout.fillWidth: true
                                            font.pixelSize: 14
                                            weight: modeRow.active ? 630 : 530
                                            color: Impulse.ink
                                            text: modeRow.modelData.name
                                        }
                                        ImpulseText {
                                            Layout.fillWidth: true
                                            wrapMode: Text.Wrap
                                            elide: Text.ElideNone
                                            font.pixelSize: 12
                                            color: Impulse.muted
                                            text: modeRow.modelData.hint
                                        }
                                    }

                                    MaterialSymbol {
                                        Layout.alignment: Qt.AlignVCenter
                                        visible: modeRow.active
                                        iconSize: 18
                                        color: Impulse.accent
                                        text: "check"
                                    }
                                }
                            }
                        }

                        ChatAction {
                            Layout.fillWidth: true
                            visible: Ai.readGrants.length > 0
                            label: Translation.tr("Clear file permissions (%1)").arg(Ai.readGrants.length)
                            symbol: "lock_reset"
                            onClicked: Ai.clearReadGrants()
                        }

                        // ---- How it should answer ----------------------------------

                        SectionLabel { text: Translation.tr("Style") }

                        Flow {
                            Layout.fillWidth: true
                            spacing: Impulse.iconGap

                            Repeater {
                                model: Ai.promptProfiles

                                delegate: ImpulseButton {
                                    id: profileChip
                                    required property var modelData
                                    readonly property bool active: profileChip.modelData.id === Ai.promptProfile

                                    implicitHeight: 32
                                    implicitWidth: profileRow.implicitWidth + 22
                                    toggled: profileChip.active
                                    colBackground: Impulse.surface
                                    colBackgroundHover: Impulse.raised
                                    onClicked: Ai.setPromptProfile(profileChip.modelData.id)

                                    contentItem: RowLayout {
                                        id: profileRow
                                        spacing: Impulse.iconGap
                                        MaterialSymbol {
                                            Layout.alignment: Qt.AlignVCenter
                                            iconSize: 16
                                            color: profileChip.active ? Impulse.accent : Impulse.muted
                                            text: profileChip.modelData.icon
                                        }
                                        ImpulseText {
                                            Layout.alignment: Qt.AlignVCenter
                                            font.pixelSize: 12
                                            weight: profileChip.active ? 630 : 530
                                            color: Impulse.ink
                                            text: profileChip.modelData.name
                                        }
                                    }

                                    StyledToolTip { text: profileChip.modelData.summary }
                                }
                            }
                        }

                        ImpulseText {
                            Layout.fillWidth: true
                            Layout.topMargin: 2
                            wrapMode: Text.Wrap
                            elide: Text.ElideNone
                            font.pixelSize: 12
                            color: Impulse.muted
                            text: Ai.promptProfileInfo?.summary ?? ""
                        }

                        // ---- Temperature ------------------------------------------

                        SectionLabel { text: Translation.tr("Temperature") }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Impulse.gap

                            StyledSlider {
                                id: temperatureSlider
                                enabled: Ai.getModel()?.supportsTemperature !== false && Ai.getModel()?.api_format !== "claude-code"
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                from: 0
                                to: 2
                                stepSize: 0.05
                                value: Ai.temperature
                                // Committed on release rather than on every move: the
                                // handle travels through dozens of values on the way to
                                // the one you meant, and each was a write to disk.
                                onPressedChanged: if (!pressed) Ai.setTemperature(temperatureSlider.value)
                                onMoved: if (!pressed) Ai.setTemperature(temperatureSlider.value)
                            }

                            ImpulseText {
                                Layout.preferredWidth: 38
                                horizontalAlignment: Text.AlignRight
                                font.family: Appearance.font.family.monospace
                                font.pixelSize: 12
                                color: Impulse.ink
                                // Follows the handle, so the number moves with your
                                // thumb even though nothing is committed until release.
                                text: temperatureSlider.enabled ? temperatureSlider.value.toFixed(2) : "—"
                            }
                        }

                        ImpulseText {
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            elide: Text.ElideNone
                            font.pixelSize: 12
                            color: Impulse.muted
                            text: temperatureSlider.enabled ? Translation.tr("Low is literal and repeatable; high wanders. 0.5 suits most work.")
                                : Translation.tr("This model controls its own temperature.")
                        }

                        // ---- Display ----------------------------------------------

                        SectionLabel { text: Translation.tr("Display") }

                        ToggleRow {
                            Layout.fillWidth: true
                            label: Translation.tr("Compact spacing")
                            hint: Translation.tr("Fits more of the conversation on screen. Text size is unchanged.")
                            checked: Ai.compactMessages
                            onToggled: enabled => Ai.setCompactMessages(enabled)
                        }

                        // ---- Keys --------------------------------------------------

                        SectionLabel { text: Translation.tr("API keys") }

                        ImpulseText {
                            Layout.fillWidth: true
                            Layout.bottomMargin: 2
                            wrapMode: Text.Wrap
                            elide: Text.ElideNone
                            font.pixelSize: 12
                            color: KeyringStorage.problem ? Impulse.danger : Impulse.muted
                            text: KeyringStorage.problem ? (KeyringStorage.unsaved
                                ? Translation.tr("Changes are only in memory. Retry to save them.")
                                : Translation.tr("Keyring unavailable. You can still paste a key."))
                                : Translation.tr("Stored in the system keyring, never in a config file. Shown masked.")
                        }
                        ChatAction {
                            visible: !!KeyringStorage.problem
                            enabled: !KeyringStorage.busy
                            symbol: "lock_open"
                            label: Translation.tr("Retry keyring")
                            onClicked: KeyringStorage.fetchKeyringData(true)
                        }

                        Repeater {
                            model: Ai.keyProviders

                            delegate: Rectangle {
                                id: providerCard
                                required property var modelData
                                readonly property string storedKey: Ai.apiKeys[providerCard.modelData.id] ?? ""
                                readonly property bool hasKey: providerCard.storedKey.length > 0
                                property bool editing: false

                                Layout.fillWidth: true
                                implicitHeight: providerColumn.implicitHeight + 2 * Impulse.controlInset
                                radius: Impulse.controlRadius
                                color: Impulse.card
                                border.width: 1
                                border.color: Impulse.line

                                ColumnLayout {
                                    id: providerColumn
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.margins: Impulse.controlInset
                                    spacing: Impulse.iconGap

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Impulse.gap

                                        MaterialSymbol {
                                            Layout.alignment: Qt.AlignVCenter
                                            iconSize: 18
                                            color: providerCard.hasKey ? Impulse.accent : Impulse.muted
                                            text: providerCard.hasKey ? "key" : "key_off"
                                        }

                                        ImpulseText {
                                            Layout.fillWidth: true
                                            Layout.minimumWidth: 0
                                            font.pixelSize: 14
                                            weight: 620
                                            color: Impulse.ink
                                            text: providerCard.modelData.name
                                        }

                                        Item {
                                            id: checkIndicator
                                            readonly property string checkState: Ai.keyCheckState[providerCard.modelData.id] ?? ""
                                            // StyledToolTip shows unconditionally when its parent
                                            // has no `hovered` property, so anything carrying one
                                            // has to provide it.
                                            property bool hovered: checkIndicatorArea.containsMouse

                                            Layout.alignment: Qt.AlignVCenter
                                            visible: checkIndicator.checkState.length > 0
                                            implicitWidth: 18
                                            implicitHeight: 18

                                            MaterialSymbol {
                                                anchors.centerIn: parent
                                                iconSize: 18
                                                color: checkIndicator.checkState === "ok" ? Impulse.accent
                                                    : checkIndicator.checkState === "checking" ? Impulse.muted
                                                    : Appearance.colors.colError
                                                text: checkIndicator.checkState === "ok" ? "check_circle"
                                                    : checkIndicator.checkState === "checking" ? "hourglass_top"
                                                    : "error"

                                                SequentialAnimation on opacity {
                                                    running: checkIndicator.checkState === "checking" && Impulse.continuous && root.visible && !!root.Window.window?.visible
                                                    loops: Animation.Infinite
                                                    alwaysRunToEnd: true
                                                    NumberAnimation { from: 1; to: 0.4; duration: Impulse.ms(600) }
                                                    NumberAnimation { from: 0.4; to: 1; duration: Impulse.ms(600) }
                                                }
                                            }

                                            MouseArea {
                                                id: checkIndicatorArea
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                acceptedButtons: Qt.NoButton
                                            }

                                            StyledToolTip {
                                                text: (Ai.keyCheckDetail[providerCard.modelData.id] ?? "").length > 0
                                                    ? Ai.keyCheckDetail[providerCard.modelData.id]
                                                    : Translation.tr("Model list accessible")
                                            }
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Impulse.tightGap

                                        ImpulseText {
                                            Layout.fillWidth: true
                                            Layout.minimumWidth: 0
                                            elide: Text.ElideRight
                                            font.family: Appearance.font.family.monospace
                                            font.pixelSize: 12
                                            color: Impulse.muted
                                            text: providerCard.hasKey ? Ai.maskKey(providerCard.storedKey)
                                                : Translation.tr("not set")
                                        }

                                        AiMessageControlButton {
                                            visible: providerCard.hasKey
                                            enabled: !Ai.checkingKey
                                            buttonIcon: "wifi_tethering"
                                            onClicked: Ai.verifyProviderKey(providerCard.modelData.id)
                                            StyledToolTip { text: Translation.tr("Check model list access") }
                                        }

                                        AiMessageControlButton {
                                            visible: providerCard.modelData.keyGetLink.length > 0 && !providerCard.hasKey
                                            buttonIcon: "open_in_new"
                                            onClicked: Qt.openUrlExternally(providerCard.modelData.keyGetLink)
                                            StyledToolTip { text: Translation.tr("Where to get one") }
                                        }

                                        AiMessageControlButton {
                                            activated: providerCard.editing
                                            buttonIcon: providerCard.hasKey ? "edit" : "add"
                                            onClicked: providerCard.editing = !providerCard.editing
                                            StyledToolTip {
                                                text: providerCard.hasKey ? Translation.tr("Replace key") : Translation.tr("Add key")
                                            }
                                        }

                                        AiMessageControlButton {
                                            id: clearKeyButton
                                            property bool armed: false
                                            visible: providerCard.hasKey
                                            buttonIcon: clearKeyButton.armed ? "delete_forever" : "delete"
                                            onClicked: {
                                                if (clearKeyButton.armed) {
                                                    Ai.setProviderKey(providerCard.modelData.id, "");
                                                    clearKeyButton.armed = false;
                                                } else {
                                                    clearKeyButton.armed = true;
                                                    clearKeyTimer.restart();
                                                }
                                            }
                                            Timer {
                                                id: clearKeyTimer
                                                interval: 2000
                                                onTriggered: clearKeyButton.armed = false
                                            }
                                            StyledToolTip {
                                                text: clearKeyButton.armed ? Translation.tr("Click again to remove")
                                                    : Translation.tr("Remove key")
                                            }
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        visible: providerCard.editing
                                        spacing: Impulse.iconGap

                                        MaterialTextField {
                                            id: keyField
                                            Layout.fillWidth: true
                                            Layout.minimumWidth: 0
                                            // The field is write-only: it starts empty even when a
                                            // key exists, so nothing puts the stored key on screen.
                                            placeholderText: Translation.tr("Paste key, then press Enter")
                                            echoMode: TextInput.Password
                                            wrapMode: TextEdit.NoWrap
                                            onAccepted: {
                                                if (keyField.text.trim().length === 0) return;
                                                Ai.setProviderKey(providerCard.modelData.id, keyField.text);
                                                keyField.text = "";
                                                providerCard.editing = false;
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ---- Memory ------------------------------------------------

                        SectionLabel { text: Translation.tr("Memory") }

                        ImpulseText {
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            elide: Text.ElideNone
                            font.pixelSize: 12
                            color: Impulse.muted
                            text: (Ai.memory?.count ?? 0) > 0
                                ? Translation.tr("Facts the assistant keeps between chats. Past conversations are searched separately and only pulled in when they match what you asked.")
                                : Translation.tr("Nothing remembered yet. Ask the assistant to remember something and it lands here.")
                        }

                        Repeater {
                            model: Ai.memory?.entries ?? []

                            delegate: Rectangle {
                                id: memoryRow
                                required property var modelData

                                Layout.fillWidth: true
                                Layout.topMargin: 2
                                implicitHeight: Math.max(memoryText.implicitHeight + 2 * Impulse.controlInset, 40)
                                radius: Impulse.controlRadius
                                color: Impulse.card
                                border.width: 1
                                border.color: Impulse.line

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: Impulse.controlInset
                                    anchors.rightMargin: Impulse.tightGap
                                    spacing: Impulse.iconGap

                                    MaterialSymbol {
                                        Layout.alignment: Qt.AlignVCenter
                                        iconSize: 16
                                        color: Impulse.muted
                                        text: "bookmark"
                                    }

                                    ImpulseText {
                                        id: memoryText
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        Layout.alignment: Qt.AlignVCenter
                                        wrapMode: Text.Wrap
                                        elide: Text.ElideNone
                                        font.pixelSize: 12
                                        color: Impulse.ink
                                        text: memoryRow.modelData.text
                                    }

                                    ImpulseButton {
                                        Layout.alignment: Qt.AlignVCenter
                                        implicitWidth: 32
                                        implicitHeight: 32
                                        colBackgroundHover: Impulse.raised
                                        onClicked: Ai.memory.forget(memoryRow.modelData.id)
                                        contentItem: MaterialSymbol {
                                            horizontalAlignment: Text.AlignHCenter
                                            text: "delete"
                                            iconSize: 18
                                            color: Impulse.muted
                                        }
                                        StyledToolTip { text: Translation.tr("Forget this") }
                                    }
                                }
                            }
                        }

                        ImpulseButton {
                            Layout.topMargin: 2
                            visible: (Ai.memory?.count ?? 0) > 1
                            implicitHeight: 32
                            implicitWidth: forgetAllRow.implicitWidth + 20
                            colBackgroundHover: Impulse.raised
                            onClicked: Ai.memory.forgetAll()
                            contentItem: RowLayout {
                                id: forgetAllRow
                                spacing: Impulse.iconGap
                                MaterialSymbol {
                                    iconSize: 18
                                    color: Appearance.colors.colError
                                    text: "delete_sweep"
                                }
                                ImpulseText {
                                    font.pixelSize: 12
                                    color: Appearance.colors.colError
                                    text: Translation.tr("Forget everything")
                                }
                            }
                        }

                        // ---- MCP ---------------------------------------------------

                        SectionLabel { text: Translation.tr("MCP servers") }

                        ImpulseText {
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            elide: Text.ElideNone
                            font.pixelSize: 12
                            color: Impulse.muted
                            text: (Ai.mcp?.toolCount ?? 0) > 0
                                ? Translation.tr("%1 tools from %2 connected servers, offered to the model alongside the built-in ones.")
                                    .arg(Ai.mcp.toolCount).arg(Ai.mcp.readyCount)
                                : Translation.tr("Programs that give the assistant extra tools. Started here, spoken to over stdio.")
                        }

                        Repeater {
                            model: Ai.mcp?.servers ?? []

                            delegate: Rectangle {
                                id: serverRow
                                required property var modelData

                                readonly property string state_: serverRow.modelData.status
                                readonly property color accent: serverRow.state_ === "ready" ? Impulse.accent
                                    : serverRow.state_ === "failed" ? Appearance.colors.colError
                                    : Impulse.muted

                                Layout.fillWidth: true
                                Layout.topMargin: 2
                                implicitHeight: serverColumn.implicitHeight + 2 * Impulse.controlInset
                                radius: Impulse.controlRadius
                                color: Impulse.card
                                border.width: 1
                                border.color: Impulse.line

                                ColumnLayout {
                                    id: serverColumn
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.margins: Impulse.controlInset
                                    spacing: Impulse.tightGap

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Impulse.gap

                                        MaterialSymbol {
                                            Layout.alignment: Qt.AlignVCenter
                                            iconSize: 18
                                            color: serverRow.accent
                                            text: serverRow.state_ === "ready" ? "check_circle"
                                                : serverRow.state_ === "failed" ? "error"
                                                : serverRow.state_ === "starting" ? "hourglass_top"
                                                : "radio_button_unchecked"
                                            SequentialAnimation on opacity {
                                                running: serverRow.state_ === "starting" && Impulse.continuous && root.visible && !!root.Window.window?.visible
                                                loops: Animation.Infinite
                                                alwaysRunToEnd: true
                                                NumberAnimation { from: 1; to: 0.4; duration: Impulse.ms(600) }
                                                NumberAnimation { from: 0.4; to: 1; duration: Impulse.ms(600) }
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            Layout.minimumWidth: 0
                                            spacing: 0

                                            ImpulseText {
                                                Layout.fillWidth: true
                                                elide: Text.ElideRight
                                                font.pixelSize: 14
                                                weight: 620
                                                color: Impulse.ink
                                                text: serverRow.modelData.name
                                            }

                                            ImpulseText {
                                                Layout.fillWidth: true
                                                visible: text.length > 0
                                                elide: Text.ElideRight
                                                font.pixelSize: 12
                                                color: Impulse.muted
                                                text: serverRow.state_ === "ready"
                                                    ? Translation.tr("%1 tools").arg(serverRow.modelData.tools.length) : ""
                                            }
                                        }

                                        ImpulseButton {
                                            Layout.alignment: Qt.AlignVCenter
                                            implicitWidth: 32
                                            implicitHeight: 32
                                            colBackgroundHover: Impulse.raised
                                            onClicked: serverRow.modelData.start()
                                            contentItem: MaterialSymbol {
                                                horizontalAlignment: Text.AlignHCenter
                                                text: "refresh"
                                                iconSize: 18
                                                color: Impulse.muted
                                            }
                                            StyledToolTip { text: Translation.tr("Reconnect") }
                                        }

                                        ImpulseButton {
                                            Layout.alignment: Qt.AlignVCenter
                                            implicitWidth: 32
                                            implicitHeight: 32
                                            colBackgroundHover: Impulse.raised
                                            onClicked: Ai.removeMcpServer(serverRow.modelData.name)
                                            contentItem: MaterialSymbol {
                                                horizontalAlignment: Text.AlignHCenter
                                                text: "delete"
                                                iconSize: 18
                                                color: Impulse.muted
                                            }
                                            StyledToolTip { text: Translation.tr("Remove this server") }
                                        }
                                    }

                                    ImpulseText {
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                        font.family: Appearance.font.family.monospace
                                        font.pixelSize: 12
                                        color: Impulse.muted
                                        text: [serverRow.modelData.command, ...(serverRow.modelData.args ?? [])].join(" ")
                                    }

                                    ImpulseText {
                                        Layout.fillWidth: true
                                        visible: text.length > 0
                                        wrapMode: Text.Wrap
                                        elide: Text.ElideNone
                                        maximumLineCount: 3
                                        font.pixelSize: 12
                                        color: Appearance.colors.colError
                                        text: serverRow.state_ === "failed" ? (serverRow.modelData.detail ?? "") : ""
                                    }
                                }
                            }
                        }

                        RowLayout { // Add a server
                            Layout.fillWidth: true
                            Layout.topMargin: 2
                            spacing: Impulse.iconGap

                            MaterialTextField {
                                id: mcpNameField
                                Layout.preferredWidth: 92
                                Layout.minimumWidth: 70
                                placeholderText: Translation.tr("Name")
                                wrapMode: TextEdit.NoWrap
                            }

                            MaterialTextField {
                                id: mcpCommandField
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                placeholderText: Translation.tr("Command, e.g. npx -y @foo/mcp")
                                wrapMode: TextEdit.NoWrap
                                Keys.onPressed: event => {
                                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                        addMcpButton.clicked();
                                        event.accepted = true;
                                    }
                                }
                            }

                            ImpulseButton {
                                id: addMcpButton
                                Layout.alignment: Qt.AlignVCenter
                                implicitWidth: 36
                                implicitHeight: 36
                                enabled: mcpNameField.text.trim().length > 0 && mcpCommandField.text.trim().length > 0
                                onClicked: {
                                    if (!enabled) return;
                                    Ai.addMcpServer(mcpNameField.text.trim(), mcpCommandField.text.trim());
                                    mcpNameField.text = "";
                                    mcpCommandField.text = "";
                                }
                                contentItem: MaterialSymbol {
                                    horizontalAlignment: Text.AlignHCenter
                                    text: "add"
                                    iconSize: 20
                                    color: Impulse.ink
                                }
                                StyledToolTip { text: Translation.tr("Add server") }
                            }
                        }

                        // ---- Chat --------------------------------------------------

                        SectionLabel { text: Translation.tr("This chat") }

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.bottomMargin: 4
                            spacing: Impulse.gap

                            ImpulseButton {
                                implicitHeight: Impulse.compactHeight
                                colBackground: Impulse.surface
                                colBackgroundHover: Impulse.raised
                                enabled: Ai.messageIDs.length > 0
                                onClicked: {
                                    Ai.exportChat();
                                    root.close();
                                }
                                contentItem: RowLayout {
                                    spacing: Impulse.iconGap
                                    MaterialSymbol {
                                        iconSize: 18
                                        color: Impulse.muted
                                        text: "download"
                                    }
                                    ImpulseText {
                                        font.pixelSize: 12
                                        color: Impulse.ink
                                        text: Translation.tr("Export as Markdown")
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }
                        }
                    }
                }
            }
        }
    }

    component SectionLabel: ImpulseText {
        Layout.fillWidth: true
        // A section heading belongs to what follows it, so it sits closer to its
        // own content than to the section it ends.
        Layout.topMargin: 14
        Layout.bottomMargin: 2
        font.pixelSize: 11
        weight: 640
        font.capitalization: Font.AllUppercase
        font.letterSpacing: 0.6
        color: Impulse.muted
    }

    component ToggleRow: Rectangle {
        id: toggleRoot
        property string label: ""
        property string hint: ""
        property bool checked: false
        signal toggled(bool enabled)

        implicitHeight: toggleColumn.implicitHeight + 2 * Impulse.controlInset
        radius: Impulse.controlRadius
        color: toggleArea.containsMouse ? Impulse.surface : "transparent"

        Behavior on color {
            ColorAnimation { duration: Impulse.ms(145) }
        }

        MouseArea {
            id: toggleArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: toggleRoot.toggled(!toggleRoot.checked)
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Impulse.controlInset
            anchors.rightMargin: Impulse.controlInset
            anchors.topMargin: Impulse.controlInset
            anchors.bottomMargin: Impulse.controlInset
            spacing: Impulse.gap

            ColumnLayout {
                id: toggleColumn
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.alignment: Qt.AlignVCenter
                spacing: Impulse.textGap

                ImpulseText {
                    Layout.fillWidth: true
                    font.pixelSize: 14
                    color: Impulse.ink
                    text: toggleRoot.label
                }
                ImpulseText {
                    Layout.fillWidth: true
                    visible: toggleRoot.hint.length > 0
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    font.pixelSize: 12
                    color: Impulse.muted
                    text: toggleRoot.hint
                }
            }

            StyledSwitch {
                Layout.alignment: Qt.AlignVCenter
                checked: toggleRoot.checked
                onToggled: toggleRoot.toggled(checked)
            }
        }
    }
}
