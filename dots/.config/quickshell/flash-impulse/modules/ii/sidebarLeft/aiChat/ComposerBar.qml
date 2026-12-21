pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets

RowLayout {
    id: root
    required property bool hasText
    required property bool modelOpen
    required property bool toolsOpen
    required property bool filesOpen
    signal modelRequested()
    signal toolsRequested()
    signal filesRequested()
    signal settingsRequested()
    signal submitted()
    readonly property bool tight: width < 385
    readonly property int size: tight ? Impulse.controlHeight : Impulse.rowHeight
    readonly property bool attached: !!Ai.pendingFilePath
    readonly property bool stops: Ai.isGenerating && !hasText && !attached
    readonly property bool canSend: (hasText || attached) && !Ai.attachmentEncoding
    function submit() {
        if (stops) Ai.abortAll()
        else if (canSend) submitted()
    }

    spacing: tight ? Impulse.textGap : Impulse.tightGap
    ImpulseButton {
        id: trigger
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        Layout.maximumWidth: 275
        Layout.preferredWidth: modelLabel.implicitWidth + (root.tight ? 38 : 62)
        implicitHeight: root.size
        toggled: root.modelOpen
        colBackgroundHover: Impulse.raised
        Accessible.name: Translation.tr("Select Model")
        onClicked: root.modelRequested()

        contentItem: RowLayout {
            spacing: Impulse.tightGap
            CustomIcon {
                Layout.leftMargin: Impulse.gap
                Layout.preferredWidth: 16
                Layout.preferredHeight: 16
                visible: !root.tight && !!Ai.models[Ai.currentModelId]?.icon
                source: Ai.models[Ai.currentModelId]?.icon ?? ""
                colorize: true
                color: Impulse.accent
            }
            ImpulseText {
                id: modelLabel
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.leftMargin: Impulse.tightGap
                animateChange: true
                text: Ai.getModel()?.name || Translation.tr("Select Model")
                color: Impulse.accent
                font.pixelSize: root.tight ? 13 : 14
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 12
                weight: 650
            }
            MaterialSymbol {
                text: root.tight && !Ai.currentModelHasApiKey ? "key" : "expand_more"
                animateChange: true
                color: Impulse.accent
                iconSize: 16
                Layout.rightMargin: Impulse.tightGap
                rotation: root.modelOpen ? 180 : 0
                Behavior on rotation { ImpulseMove { time: 170 } }
            }
        }
        StyledToolTip { text: modelLabel.text + "  ·  Ctrl+M" }
    }
    PermissionModeChip { size: root.size; compact: root.tight }
    Item { Layout.fillWidth: true; Layout.preferredWidth: 0; Layout.maximumWidth: Math.max(0, root.width - 450) }
    ChatIcon {
        visible: !root.tight && Ai.apiKeysLoaded && !Ai.currentModelHasApiKey
        size: root.size
        symbol: "key_off"
        ink: Impulse.danger
        hint: Translation.tr("No API key for this model — click to add one")
        onClicked: root.settingsRequested()
    }
    ChatIcon {
        size: root.size
        toggled: root.toolsOpen
        symbol: Ai.effectiveTool === "functions" ? "handyman" : Ai.effectiveTool === "search" ? "search" : "block"
        hint: Translation.tr("Tools — %1").arg(Ai.effectiveTool)
        onClicked: root.toolsRequested()
    }
    ChatIcon {
        size: root.size
        toggled: root.filesOpen || root.attached
        symbol: "attach_file"
        hint: Translation.tr("Attach file")
        onClicked: root.filesRequested()
    }
    ChatIcon {
        id: send
        size: root.size
        glyphSize: 22
        enabled: root.canSend || root.stops
        ink: enabled ? Impulse.warmInk : Impulse.muted
        colBackground: enabled ? Impulse.warm : Impulse.surface
        colBackgroundHover: Qt.lighter(Impulse.warm, 1.08)
        buttonColor: down ? Qt.darker(Impulse.warm, 1.09) : hovered && enabled ? colBackgroundHover : colBackground
        symbol: root.stops ? "stop" : Ai.isGenerating ? "schedule_send" : "arrow_upward"
        hint: root.stops ? Translation.tr("Stop generating") : Ai.isGenerating
            ? Translation.tr("Queue message") : Translation.tr("Send message")
        onClicked: root.submit()
    }
}
