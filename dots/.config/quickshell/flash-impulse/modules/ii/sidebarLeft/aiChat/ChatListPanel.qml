pragma ComponentBehavior: Bound

import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

/**
 * Chat history sheet. Opaque so the conversation behind it never shows through.
 * Titles and previews are filtered in memory; message text is searched out of
 * process and only once the query is long enough to be worth it.
 */
Item {
    id: root

    property bool shown: false
    // Shared across recycled rows so only one delete can be armed at a time.
    property string armedDeleteId: ""
    property string renaming: ""
    property bool openError: false
    function cancelRename() {
        root.renaming = ""
        contentLoader.item?.focusSearch()
    }

    readonly property int totalCount: Ai.chatIndex?.length ?? 0

    signal requestClose

    function open(focusSearch) {
        root.shown = true;
        if (focusSearch) Qt.callLater(() => { if (root.shown) contentLoader.item?.focusSearch() })
    }

    function close() {
        if (!root.shown) return;
        root.shown = false;
        root.renaming = ""
        root.openError = false
        root.armedDeleteId = "";
        deleteConfirmTimer.stop();
        contentLoader.item?.clearSearch();
        root.requestClose();
    }

    function armDelete(id) {
        if (root.armedDeleteId === id) {
            root.armedDeleteId = "";
            deleteConfirmTimer.stop();
            Ai.deleteChat(id);
        } else {
            root.armedDeleteId = id;
            deleteConfirmTimer.restart();
        }
    }

    visible: root.shown || opacity > 0
    enabled: root.shown
    opacity: root.shown ? 1 : 0
    Behavior on opacity { ImpulseMove { time: root.shown ? 175 : 125 } }

    Connections {
        target: Ai
        function onChatListRequested() {
            // Toggles, like the settings sheet — the call that opened it closes it.
            if (root.shown) root.close();
            else root.open(true);
        }
    }

    Timer {
        id: deleteConfirmTimer
        interval: 2000
        onTriggered: root.armedDeleteId = ""
    }

    // ---- searching ---------------------------------------------------------

    property string query: (contentLoader.item?.searchText ?? "").trim()
    // Ids whose message text matched, from the out-of-process search.
    property var contentMatches: []

    readonly property var results: {
        const q = root.query.toLowerCase();
        const index = Ai.chatIndex ?? [];
        if (q.length === 0) return index;
        const matched = root.contentMatches;
        return index.filter(e => {
            if ((e.title ?? "").toLowerCase().indexOf(q) !== -1) return true;
            if ((e.preview ?? "").toLowerCase().indexOf(q) !== -1) return true;
            return matched.indexOf(e.id) !== -1;
        });
    }

    // Section headers folded into the same flat list, so one ListView renders
    // both and the sections scroll with their rows.
    readonly property var rows: {
        const out = [];
        let currentBucket = "";
        const list = root.results;
        for (let i = 0; i < list.length; i++) {
            const bucket = root.bucketFor(list[i].updatedAt ?? 0);
            if (bucket !== currentBucket) {
                currentBucket = bucket;
                out.push({ kind: "header", id: `header-${bucket}`, label: bucket });
            }
            out.push({ kind: "chat", id: list[i].id, entry: list[i] });
        }
        return out;
    }

    function bucketFor(stamp) {
        if (!stamp) return Translation.tr("Older");
        const now = new Date();
        const midnight = new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime();
        if (stamp >= midnight) return Translation.tr("Today");
        if (stamp >= midnight - 86400000) return Translation.tr("Yesterday");
        if (stamp >= midnight - 7 * 86400000) return Translation.tr("Previous 7 days");
        if (stamp >= midnight - 30 * 86400000) return Translation.tr("Previous 30 days");
        return Translation.tr("Older");
    }

    onQueryChanged: {
        root.contentMatches = [];
        contentSearchDebounce.stop();
        contentSearch.running = false;
        // One character matches nearly everything; don't spawn a scan for it.
        if (root.query.length >= 2) contentSearchDebounce.restart();
    }

    Timer {
        id: contentSearchDebounce
        interval: 200
        onTriggered: {
            contentSearch.requestedQuery = root.query;
            contentSearch.running = false;
            contentSearch.running = true;
        }
    }

    Process {
        id: contentSearch
        property string requestedQuery: ""
        command: ["python3", "-c", `
import glob, json, os, sys
needle = sys.argv[2].lower()
hits = []
for path in glob.glob(os.path.join(sys.argv[1], "chat_*.json")):
    try:
        with open(path) as f:
            chat = json.load(f)
    except Exception:
        continue
    for m in (chat.get("messages") or []):
        if needle in (m.get("rawContent") or "").lower():
            hits.append(chat.get("id") or os.path.basename(path)[5:-5])
            break
print(json.dumps({"query": sys.argv[2], "hits": hits}))
`, Directories.aiChats, contentSearch.requestedQuery]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const parsed = JSON.parse(text);
                    // Echoing the query guards against a slow scan for a previous
                    // query landing after the field has moved on.
                    if (parsed?.query === root.query && Array.isArray(parsed.hits)) {
                        root.contentMatches = parsed.hits;
                    }
                } catch (e) {
                    // A failed scan just means title-only results; not worth surfacing.
                }
            }
        }
    }

    // ---- chrome ------------------------------------------------------------

    Rectangle {
        id: panel
        width: root.width
        height: root.height
        transform: Translate { y: 12 * (1 - root.opacity) }
        // Opaque, unlike the layer colours which are semi-transparent by design.
        color: Impulse.base
        radius: Impulse.panelRadius

        // hoverEnabled swallows hover as well as clicks, so controls underneath
        // don't keep showing tooltips over the sheet.
        MouseArea { anchors.fill: parent; hoverEnabled: true }

        // Built on first open, like the settings sheet.
        Loader {
            id: contentLoader
            anchors.fill: parent
            anchors.margins: Impulse.panelInset
            active: root.shown || root.opacity > 0
            sourceComponent: ColumnLayout {
                property alias searchText: searchField.text
                ImpulseText {
                    Layout.fillWidth: true
                    visible: root.openError || !Ai.canSwitchChat
                    color: root.openError ? Impulse.danger : Impulse.accent
                    wrapMode: Text.Wrap
                    text: root.openError ? Translation.tr("Could not open this chat") : Translation.tr("Finish or stop the current reply first")
                }
                function focusSearch() { searchField.forceActiveFocus(); }
                function clearSearch() { searchField.text = ""; }

                spacing: Impulse.gap

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Impulse.tightGap

                    ImpulseText {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        font.pixelSize: 21
                        weight: Font.DemiBold
                        color: Impulse.ink
                        text: Translation.tr("Chats")
                    }

                    ImpulseText {
                        Layout.alignment: Qt.AlignVCenter
                        Layout.rightMargin: Impulse.tightGap
                        font.pixelSize: 13
                        weight: Font.Medium
                        color: Impulse.muted
                        text: root.query.length > 0
                            ? root.results.length + " / " + root.totalCount
                            : String(root.totalCount)
                    }

                    ImpulseButton {
                        implicitWidth: Impulse.touchHeight
                        implicitHeight: Impulse.touchHeight
                        buttonRadius: Impulse.controlRadius
                        colBackground: Impulse.warmTint
                        colBackgroundHover: Qt.alpha(Impulse.accent, 0.22)
                        enabled: Ai.canSwitchChat
                        onClicked: {
                            Ai.newChat();
                            root.close();
                        }
                        contentItem: MaterialSymbol {
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: "add"
                            iconSize: 22
                            color: Impulse.accent
                        }
                        StyledToolTip { text: Translation.tr("New chat") }
                    }

                    ImpulseButton {
                        implicitWidth: Impulse.touchHeight
                        implicitHeight: Impulse.touchHeight
                        buttonRadius: Impulse.controlRadius
                        colBackground: "transparent"
                        colBackgroundHover: Impulse.raised
                        onClicked: root.close()
                        contentItem: MaterialSymbol {
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: "close"
                            iconSize: 22
                            color: Impulse.ink
                        }
                        StyledToolTip { text: Translation.tr("Close (Esc)") }
                    }
                }

                Rectangle {
                    id: searchBox
                    Layout.fillWidth: true
                    implicitHeight: Impulse.rowHeight
                    radius: Impulse.controlRadius
                    color: Impulse.field
                    border.width: 1
                    border.color: searchField.activeFocus ? Impulse.accent : Impulse.line

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Impulse.controlInset
                        anchors.rightMargin: Impulse.tightGap
                        spacing: Impulse.iconGap

                        MaterialSymbol {
                            Layout.alignment: Qt.AlignVCenter
                            text: "search"
                            iconSize: 18
                            color: searchField.activeFocus ? Impulse.accent : Impulse.muted
                        }

                        TextField {
                            id: searchField
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            background: null
                            padding: 0
                            leftPadding: 0
                            rightPadding: 0
                            topPadding: 0
                            bottomPadding: 0
                            verticalAlignment: TextInput.AlignVCenter
                            font.family: Appearance.font.family.main
                            font.pixelSize: 14
                            color: Impulse.ink
                            placeholderTextColor: Impulse.muted
                            selectionColor: Impulse.warm
                            selectedTextColor: Impulse.warmInk
                            selectByMouse: true
                            clip: true
                            placeholderText: Translation.tr("Search chats")
                            Keys.onPressed: event => {
                                if (event.key === Qt.Key_Escape) {
                                    root.close();
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                    if (root.results.length > 0) root.openChat(root.results[0].id);
                                    event.accepted = true;
                                }
                            }
                        }

                        ImpulseButton {
                            visible: searchField.text.length > 0
                            Layout.alignment: Qt.AlignVCenter
                            implicitWidth: 32
                            implicitHeight: 32
                            buttonRadius: Impulse.smallRadius
                            colBackground: "transparent"
                            colBackgroundHover: Impulse.raised
                            onClicked: {
                                searchField.text = "";
                                searchField.forceActiveFocus();
                            }
                            contentItem: MaterialSymbol {
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                text: "close"
                                iconSize: 16
                                color: Impulse.muted
                            }
                            StyledToolTip { text: Translation.tr("Clear search") }
                        }
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: root.rows.length === 0

                    ColumnLayout {
                        anchors.centerIn: parent
                        width: Math.max(0, parent.width - Impulse.panelInset * 2)
                        spacing: Impulse.iconGap

                        MaterialSymbol {
                            Layout.alignment: Qt.AlignHCenter
                            iconSize: 44
                            color: Impulse.muted
                            text: root.query.length > 0 ? "search_off" : "forum"
                        }

                        ImpulseText {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.Wrap
                            font.pixelSize: 14
                            weight: Font.Medium
                            color: Impulse.muted
                            text: root.query.length > 0
                                ? Translation.tr("Nothing matched")
                                : Translation.tr("No chats yet")
                        }
                    }
                }

                ListView {
                    id: chatList
                    visible: root.rows.length > 0
                    ScrollEdgeFade { target: chatList; color: Impulse.base }
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: StyledScrollBar { implicitWidth: 10 }
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 2

                    model: ScriptModel {
                        values: root.rows
                    }

                    delegate: DelegateChooser {
                        role: "kind"

                        DelegateChoice {
                            roleValue: "header"
                            Item {
                                id: sectionHeader
                                required property var modelData
                                width: ListView.view ? ListView.view.width : 0
                                implicitHeight: 30

                                ImpulseText {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: 4
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                    font.pixelSize: 11
                                    weight: Font.DemiBold
                                    font.capitalization: Font.AllUppercase
                                    font.letterSpacing: 0.6
                                    color: Impulse.muted
                                    text: sectionHeader.modelData.label
                                }
                            }
                        }

                        DelegateChoice {
                            roleValue: "chat"
                            Rectangle {
                                id: chatRow
                                required property var modelData
                                readonly property bool editing: root.renaming === chatRow.entry.id
                                function saveName() {
                                    const value = titleEdit.text.trim()
                                    if (!value) return
                                    const id = chatRow.entry.id
                                    root.cancelRename()
                                    Ai.renameChat(id, value)
                                }

                                readonly property var entry: chatRow.modelData.entry
                                readonly property bool isCurrent: chatRow.entry.id === Ai.currentChatId
                                readonly property bool armed: root.armedDeleteId === chatRow.entry.id

                                width: ListView.view ? ListView.view.width : 0
                                implicitHeight: rowColumn.implicitHeight + 20
                                radius: Impulse.cardRadius
                                color: chatRow.isCurrent ? Impulse.warmTint
                                    : rowMouseArea.containsMouse ? Impulse.raised
                                    : "transparent"
                                border.width: chatRow.isCurrent ? 1 : 0
                                border.color: Qt.alpha(Impulse.accent, 0.35)

                                Behavior on color {
                                    ColorAnimation { duration: Impulse.ms(120) }
                                }

                                scale: rowMouseArea.pressed ? 0.985 : 1
                                Behavior on scale {
                                    NumberAnimation { duration: Impulse.ms(100); easing.type: Easing.OutCubic }
                                }

                                Rectangle { // Marks the conversation you're in
                                    anchors.left: parent.left
                                    anchors.leftMargin: 2
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 3
                                    height: chatRow.isCurrent ? parent.height - 20 : 0
                                    radius: 2
                                    color: Impulse.accent
                                    Behavior on height {
                                        NumberAnimation { duration: Impulse.ms(120) }
                                    }
                                }

                                MouseArea {
                                    id: rowMouseArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: !chatRow.editing && (Ai.canSwitchChat || chatRow.isCurrent)
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.openChat(chatRow.entry.id)
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: Impulse.tightGap
                                    anchors.topMargin: 10
                                    anchors.bottomMargin: 10
                                    spacing: Impulse.tightGap

                                    ColumnLayout {
                                        id: rowColumn
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        spacing: Impulse.textGap

                                        TextField {
                                            id: titleEdit
                                            Layout.fillWidth: true
                                            Layout.minimumWidth: 0
                                            implicitHeight: Impulse.rowHeight
                                            visible: chatRow.editing
                                            color: Impulse.ink
                                            selectionColor: Impulse.warm
                                            selectedTextColor: Impulse.warmInk
                                            Accessible.name: Translation.tr("Rename chat")
                                            selectByMouse: true
                                            font.family: Appearance.font.family.main
                                            font.pixelSize: 14
                                            background: Rectangle {
                                                radius: Impulse.controlRadius
                                                color: Impulse.base
                                                border.color: Impulse.accent
                                            }
                                            onAccepted: chatRow.saveName()
                                            Keys.onEscapePressed: root.cancelRename()
                                        }
                                        ImpulseText {
                                            id: nameLabel
                                            visible: !chatRow.editing
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            maximumLineCount: 1
                                            font.pixelSize: 14
                                            weight: chatRow.isCurrent ? Font.DemiBold : Font.Medium
                                            color: chatRow.isCurrent ? Impulse.accent : Impulse.ink
                                            // Both fields are empty strings on a chat
                                            // with no user turn, so ?? would still
                                            // leave a blank title.
                                            text: (chatRow.entry.title ?? "").length > 0 ? chatRow.entry.title
                                                : (chatRow.entry.preview ?? "").length > 0 ? chatRow.entry.preview
                                                : Translation.tr("Untitled chat")
                                        }

                                        ImpulseText {
                                            Layout.fillWidth: true
                                            visible: text.length > 0
                                            elide: Text.ElideRight
                                            maximumLineCount: 1
                                            font.pixelSize: 13
                                            weight: Font.Normal
                                            color: Impulse.muted
                                            // Already shown as the name when there's no
                                            // title; repeating it would print it twice.
                                            text: (chatRow.entry.title ?? "").length > 0
                                                ? (chatRow.entry.preview ?? "") : ""
                                        }

                                        ImpulseText {
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            maximumLineCount: 1
                                            font.pixelSize: 11
                                            weight: Font.Normal
                                            color: Impulse.muted
                                            text: root.describeEntry(chatRow.entry)
                                        }
                                    }

                                    ChatIcon {
                                        ink: chatRow.editing ? Impulse.accent : Impulse.muted
                                        size: Impulse.controlHeight
                                        glyphSize: 18
                                        hint: chatRow.editing ? Translation.tr("Save") : Translation.tr("Rename chat")
                                        symbol: chatRow.editing ? "check" : "edit"
                                        onClicked: {
                                            if (chatRow.editing) chatRow.saveName()
                                            else {
                                                root.armedDeleteId = ""
                                                root.renaming = chatRow.entry.id
                                                titleEdit.text = nameLabel.text
                                                titleEdit.forceActiveFocus()
                                                titleEdit.selectAll()
                                            }
                                        }
                                    }
                                    ChatIcon {
                                        visible: chatRow.editing
                                        size: Impulse.controlHeight
                                        hint: Translation.tr("Cancel")
                                        symbol: "close"
                                        onClicked: root.cancelRename()
                                    }
                                    ImpulseButton {
                                        id: deleteButton
                                        visible: !chatRow.editing
                                        enabled: Ai.canSwitchChat || !chatRow.isCurrent
                                        Accessible.name: Translation.tr("Delete chat")
                                        Layout.alignment: Qt.AlignVCenter
                                        implicitWidth: Impulse.rowHeight
                                        implicitHeight: Impulse.rowHeight
                                        buttonRadius: Impulse.controlRadius
                                        colBackground: chatRow.armed
                                            ? Qt.alpha(Impulse.danger, 0.16)
                                            : "transparent"
                                        colBackgroundHover: chatRow.armed
                                            ? Qt.alpha(Impulse.danger, 0.24)
                                            : Impulse.raised
                                        onClicked: root.armDelete(chatRow.entry.id)
                                        contentItem: MaterialSymbol {
                                            horizontalAlignment: Text.AlignHCenter
                                            verticalAlignment: Text.AlignVCenter
                                            animateChange: true
                                            text: chatRow.armed ? "delete_forever" : "delete"
                                            iconSize: 20
                                            color: chatRow.armed ? Impulse.danger : Impulse.muted
                                        }
                                        StyledToolTip {
                                            text: chatRow.armed ? Translation.tr("Click again to delete")
                                                : Translation.tr("Delete chat")
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    function openChat(id) {
        if (!Ai.canSwitchChat && id !== Ai.currentChatId) return
        if (id === Ai.currentChatId) {
            root.close();
            return;
        }
        Ai.persistCurrentChat();
        if (Ai.loadChatById(id)) root.close();
        else root.openError = true;
    }

    function describeEntry(entry) {
        const parts = [];
        const stamp = entry.updatedAt ?? 0;
        if (stamp > 0) parts.push(root.relativeTime(stamp));
        const count = entry.messageCount ?? 0;
        if (count > 0) parts.push(count === 1 ? Translation.tr("1 message")
            : Translation.tr("%1 messages").arg(count));
        if ((entry.model ?? "").length > 0) parts.push(Ai.catalog.historicalName(entry.model));
        return parts.join(" · ");
    }

    function relativeTime(stamp) {
        const minutes = Math.floor((Date.now() - stamp) / 60000);
        if (minutes < 1) return Translation.tr("just now");
        if (minutes < 60) return Translation.tr("%1 min ago").arg(minutes);
        const hours = Math.floor(minutes / 60);
        if (hours < 24) return Translation.tr("%1 h ago").arg(hours);
        const days = Math.floor(hours / 24);
        if (days < 7) return Translation.tr("%1 d ago").arg(days);
        return new Date(stamp).toLocaleDateString(Qt.locale(), Locale.ShortFormat);
    }
}
