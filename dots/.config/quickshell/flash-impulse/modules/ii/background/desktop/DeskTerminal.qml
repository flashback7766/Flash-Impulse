pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.modules.common
import qs.modules.common.widgets
import qs.services
import "keys.js" as TerminalKeys

Item {
    id: root
    required property bool editing
    required property var settings
    required property string output
    required property bool committed
    property bool missing: false
    property bool ended: false
    property int offset: 0
    property string pendingPaste: ""
    property string screenHtml: ""
    property real wheelDelta: 0
    property int tracking: 0
    property var pictures: []
    readonly property real cellWidth: Math.max(1, metrics.contentWidth / 8)
    readonly property bool reporting: settings.mouse && tracking > 0 && !editing && !offset && !pendingPaste && client.running

    function report(action, button, px, py, mods, count = 1) {
        const x = Math.floor(px / cellWidth) + 1
        const y = Math.floor(py / metrics.rowHeight) + 1
        if (action === "move" && pointer.lastX === x && pointer.lastY === y) return
        pointer.lastX = x
        pointer.lastY = y
        send({mouse: {action, button, x, y, count,
            mods: (mods & Qt.AltModifier ? 8 : 0) | (mods & Qt.ControlModifier ? 16 : 0)}})
    }
    readonly property int cols: Math.max(10, Math.min(350, Math.floor((view.width - 1) / Math.max(1, metrics.contentWidth / 8))))
    readonly property int rows: Math.max(3, Math.min(150, Math.floor(view.height / metrics.rowHeight)))

    function send(message) {
        if (client.running && !editing)
            client.write(JSON.stringify(message) + "\n")
    }
    function start() {
        if (!committed || editing || client.running || !visible) return
        ended = false
        missing = false
        screenHtml = ""
        client.command = ["python3", "-B", "-u", Quickshell.shellPath("scripts/desktop/terminal/bridge.py"),
                          output, String(cols), String(rows)]
        client.running = true
        Qt.callLater(() => root.send({cell:[root.cellWidth, metrics.rowHeight]}))
    }
    function paste() {
        const text = Quickshell.clipboardText.slice(0, 65536).replace(/[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]/g, "")
        if (/[\r\n]/.test(text)) pendingPaste = text
        else if (text) send({paste:text})
    }
    function scroll(count) {
        view.deselect()
        send({scroll:count})
    }
    onEditingChanged: {
        pendingPaste = ""
        if (editing) contextMenu.close()
        if (!editing) resize.restart()
    }
    onCommittedChanged: if (committed) resize.restart()
    onCellWidthChanged: resize.restart()
    onColsChanged: resize.restart()
    onRowsChanged: resize.restart()
    Component.onCompleted: resize.restart()
    Timer {
        id: resize
        interval: 85
        onTriggered: {
            if (client.running) root.send({cols:root.cols, rows:root.rows, cell:[root.cellWidth, metrics.rowHeight]})
            else if (!root.ended) root.start()
        }
    }
    Process {
        id: client
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                const frame = JSON.parse(line)
                if (frame.missing) root.missing = true
                else {
                    root.tracking = frame.mode ?? 0
                    if (frame.images !== undefined) root.pictures = frame.images
                    root.offset = frame.offset
                    root.screenHtml = frame.html
                }
            }
        }
        onExited: { root.pendingPaste = ""; root.pictures = []; root.tracking = 0; root.ended = true; root.screenHtml = ""; root.pendingPaste = "" }
    }
    // RichText uses rounded QTextDocument line boxes. FontMetrics alone can
    // overestimate the number of rows and clip the bottom of a TUI.
    TextEdit {
        id: metrics
        visible: false
        readOnly: true
        textFormat: TextEdit.RichText
        font: view.font
        text: "<pre style='margin:0'>MMMMMMMM<br>MMMMMMMM</pre>"
        readonly property real rowHeight: Math.max(1, Math.ceil(contentHeight / 2))
    }
    TextEdit {
        id: view
        anchors.fill: parent
        anchors.margins: Math.round(Impulse.cardInset * root.settings.padding / 100)
        clip: true
        enabled: !root.editing
        readOnly: true
        selectByMouse: true
        persistentSelection: true
        textFormat: TextEdit.RichText
        text: root.screenHtml
        color: root.settings.ink || Impulse.ink
        selectionColor: root.settings.accent || "#875635"
        selectedTextColor: "white"
        font.family: root.settings.font || Appearance.font.family.monospace
        font.pixelSize: root.settings.fontSize
        font.kerning: false
        font.features: ({"liga":0,"calt":0})
        wrapMode: TextEdit.NoWrap
        activeFocusOnPress: true
        Keys.priority: Keys.BeforeItem
        Keys.onPressed: event => {
            event.accepted = true
            const shift = event.modifiers & Qt.ShiftModifier
            const ctrl = event.modifiers & Qt.ControlModifier
            if (root.pendingPaste) {
                if (event.key === Qt.Key_Escape) root.pendingPaste = ""
                return
            }
            if (ctrl && shift && event.key === Qt.Key_C) { view.copy(); return }
            if ((ctrl && shift && event.key === Qt.Key_V) || (shift && event.key === Qt.Key_Insert)) {
                root.paste()
                return
            }
            if (shift && (event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown)) {
                root.scroll((root.rows - 1) * (event.key === Qt.Key_PageUp ? 1 : -1))
                return
            }
            const key = TerminalKeys.encode(event, Qt)
            if (key) { view.deselect(); root.send({key}) }
        }
        Repeater {
            model: root.settings.images ? root.pictures : []
            delegate: Image {
                required property var modelData
                x: modelData.x * root.cellWidth
                y: modelData.y * metrics.rowHeight
                width: modelData.w * root.cellWidth
                height: modelData.h * metrics.rowHeight
                visible: !root.offset
                cache: false
                source: modelData.src
            }
        }
        MouseArea {
            id: pointer
            anchors.fill: parent
            acceptedButtons: root.reporting ? Qt.LeftButton | Qt.MiddleButton | Qt.RightButton : Qt.RightButton
            hoverEnabled: root.tracking === 1003
            preventStealing: true
            property int lastX: -1
            property int lastY: -1
            property int held: 3
            onPressed: event => {
                if (event.button === Qt.RightButton && (!root.reporting || event.modifiers & Qt.ShiftModifier)) {
                    if (!root.pendingPaste && client.running) {
                        view.forceActiveFocus()
                        contextMenu.x = Math.max(0, Math.min(view.x + event.x, root.width - contextMenu.width))
                        contextMenu.y = Math.max(0, Math.min(view.y + event.y, root.height - contextMenu.height))
                        contextMenu.open()
                    }
                    return
                }
                if (event.modifiers & Qt.ShiftModifier) { event.accepted = false; return }
                view.forceActiveFocus()
                held = event.button === Qt.LeftButton ? 0 : event.button === Qt.MiddleButton ? 1 : 2
                root.report("press", held, event.x, event.y, event.modifiers)
            }
            onReleased: event => {
                if (held === 3) return
                root.report("release", held, event.x, event.y, event.modifiers)
                held = 3
            }
            onCanceled: {
                if (held !== 3) root.report("release", held, mouseX, mouseY, 0)
                held = 3
            }
            onPositionChanged: event => {
                if (root.reporting && !contextMenu.visible && root.tracking >= 1002 && !(event.modifiers & Qt.ShiftModifier))
                    root.report("move", held, event.x, event.y, event.modifiers)
            }
            onWheel: event => {
                root.wheelDelta += root.settings.scrollSpeed / 100 * (Math.abs(event.angleDelta.y) === 120 ? event.angleDelta.y / 120
                    : event.pixelDelta.y ? event.pixelDelta.y / metrics.rowHeight : event.angleDelta.y / 40)
                const lines = Math.trunc(root.wheelDelta)
                if (lines) {
                    if (root.reporting && !(event.modifiers & Qt.ShiftModifier))
                        root.report("press", lines > 0 ? 64 : 65, event.x, event.y, event.modifiers, Math.abs(lines))
                    else root.scroll(lines)
                    root.wheelDelta -= lines
                }
                event.accepted = true
            }
        }
    }

    // Nothing takes space from the grid. Mouse-aware programs retain their
    // own right-click unless the user holds Shift for local actions.
    component Action: ImpulseButton {
        id: action
        required property string symbol
        required property string label
        property bool iconOnly: false
        implicitWidth: iconOnly ? Impulse.rowHeight : inner.implicitWidth + 2 * Impulse.controlInset
        implicitHeight: Impulse.rowHeight
        Accessible.name: label
        contentItem: RowLayout {
            id: inner
            spacing: Impulse.gap
            MaterialSymbol {
                Layout.alignment: Qt.AlignCenter
                text: action.symbol
                iconSize: 18
                color: action.toggled ? Impulse.accent : Impulse.ink
            }
            ImpulseText {
                visible: !action.iconOnly
                Layout.fillWidth: true
                text: action.label
                font.pixelSize: 13
            }
        }
        StyledToolTip { text: action.iconOnly ? action.label : "" }
    }
    Popup {
        id: contextMenu
        parent: root
        padding: Impulse.tightGap
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        background: Rectangle { radius: Impulse.cardRadius; color: Impulse.base }
        contentItem: ColumnLayout {
            spacing: Impulse.textGap
            Action {
                Layout.fillWidth: true
                symbol: "content_copy"
                label: Translation.tr("Copy")
                enabled: view.selectedText.length > 0
                onClicked: {
                    view.copy()
                    view.deselect()
                    contextMenu.close()
                    view.forceActiveFocus()
                }
            }
            Action {
                Layout.fillWidth: true
                symbol: "content_paste"
                label: Translation.tr("Paste")
                onClicked: {
                    contextMenu.close()
                    view.forceActiveFocus()
                    root.paste()
                }
            }
        }
    }
    Rectangle {
        visible: !!root.pendingPaste
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Impulse.gap
        radius: Impulse.cardRadius
        color: Impulse.base
        width: Math.min(root.width - 2 * Impulse.gap, confirmation.implicitWidth + 2 * Impulse.cardInset)
        height: confirmation.implicitHeight + 2 * Impulse.tightGap
        RowLayout {
            id: confirmation
            anchors.centerIn: parent
            width: parent.width - 2 * Impulse.gap
            spacing: Impulse.tightGap
            ImpulseText {
                Layout.fillWidth: true
                Layout.leftMargin: Impulse.tightGap
                text: Translation.tr("Paste multiple lines?")
                wrapMode: Text.Wrap
                font.pixelSize: 13
            }
            Action {
                symbol: "close"
                iconOnly: true
                label: Translation.tr("Cancel")
                onClicked: { root.pendingPaste = ""; view.forceActiveFocus() }
            }
            Action {
                symbol: "check"
                iconOnly: true
                toggled: true
                label: Translation.tr("Paste")
                onClicked: {
                    root.send({paste: root.pendingPaste})
                    root.pendingPaste = ""
                    view.forceActiveFocus()
                }
            }
        }
    }
    Action {
        visible: root.settings.scrollHint && root.offset > 0 && !root.editing && !root.pendingPaste && client.running
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: Impulse.gap
        colBackground: Impulse.base
        symbol: "arrow_downward"
        label: String(root.offset)
        Accessible.name: Translation.tr("Scroll to bottom")
        onClicked: { root.scroll(-root.offset); view.forceActiveFocus() }
    }
    ColumnLayout {
        anchors.centerIn: parent
        spacing: Impulse.gap
        visible: !root.committed || root.ended
        ImpulseText {
            Layout.alignment: Qt.AlignHCenter
            text: !root.committed ? Translation.tr("Save to start a shell")
                : root.missing ? Translation.tr("Install tmux to use the terminal") : Translation.tr("Session closed")
        }
        Action {
            Layout.alignment: Qt.AlignHCenter
            visible: root.ended && !root.editing
            symbol: "refresh"
            label: Translation.tr("Restart")
            toggled: true
            onClicked: { root.start(); view.forceActiveFocus() }
        }
    }
}
