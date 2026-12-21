pragma ComponentBehavior: Bound
import QtQuick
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
    readonly property bool reporting: tracking > 0 && !editing && !offset && !pendingPaste && client.running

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
        if (!editing) resize.restart()
    }
    onCommittedChanged: if (committed) resize.restart()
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
        onExited: { root.pictures = []; root.tracking = 0; root.ended = true; root.screenHtml = ""; root.pendingPaste = "" }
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
    Rectangle {
        anchors.fill: parent
        radius: Impulse.cardRadius
        color: "transparent"
        border.color: view.activeFocus && !root.editing ? Impulse.accent : Impulse.line
    }
    RowLayout {
        id: header
        anchors { top: parent.top; left: parent.left; right: parent.right; margins: Impulse.cardInset }
        height: 28
        spacing: Impulse.iconGap
        MaterialSymbol { text: "terminal"; iconSize: 18; color: Impulse.accent }
        ImpulseText {
            Layout.fillWidth: true
            color: Impulse.ink
            text: root.pendingPaste ? Translation.tr("Paste multiple lines?") : Translation.tr("Terminal")
            weight: 620
        }
        ImpulseText {
            visible: !root.pendingPaste
            color: Impulse.muted
            font.pixelSize: 12
            text: (root.offset ? "↑ " + root.offset + "   " : "") + root.cols + " × " + root.rows
        }
        component Tool: ImpulseButton {
            required property string symbol
            implicitWidth: 32
            implicitHeight: 30
            enabled: !root.editing
            MaterialSymbol { anchors.centerIn: parent; text: parent.symbol; iconSize: 17; color: Impulse.ink }
        }
        Tool {
            visible: !!root.pendingPaste
            symbol: "close"
            Accessible.name: Translation.tr("Cancel")
            onClicked: { root.pendingPaste = ""; view.forceActiveFocus() }
        }
        Tool {
            visible: !root.pendingPaste && view.selectedText.length > 0
            symbol: "content_copy"
            Accessible.name: Translation.tr("Copy")
            onClicked: { view.copy(); view.deselect(); view.forceActiveFocus() }
        }
        Tool {
            visible: client.running && !root.editing
            symbol: root.pendingPaste ? "check" : "content_paste"
            Accessible.name: Translation.tr("Paste")
            onClicked: {
                if (root.pendingPaste) {
                    root.send({paste:root.pendingPaste})
                    root.pendingPaste = ""
                } else root.paste()
                view.forceActiveFocus()
            }
        }
        Tool {
            visible: root.ended
            symbol: "refresh"
            Accessible.name: Translation.tr("Restart")
            onClicked: { root.start(); view.forceActiveFocus() }
        }
    }
    TextEdit {
        id: view
        anchors { top: header.bottom; bottom: parent.bottom; left: parent.left; right: parent.right
                  margins: Impulse.cardInset; topMargin: Impulse.gap }
        clip: true
        enabled: !root.editing
        readOnly: true
        selectByMouse: true
        persistentSelection: true
        textFormat: TextEdit.RichText
        text: root.screenHtml
        color: Impulse.ink
        selectionColor: "#875635"
        selectedTextColor: "white"
        font.family: Appearance.font.family.monospace
        font.pixelSize: 14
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
            model: root.pictures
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
            acceptedButtons: root.reporting ? Qt.LeftButton | Qt.MiddleButton | Qt.RightButton : Qt.NoButton
            hoverEnabled: root.tracking === 1003
            preventStealing: true
            property int lastX: -1
            property int lastY: -1
            property int held: 3
            onPressed: event => {
                if (event.modifiers & Qt.ShiftModifier) { event.accepted = false; return }
                view.forceActiveFocus()
                held = event.button === Qt.LeftButton ? 0 : event.button === Qt.MiddleButton ? 1 : 2
                root.report("press", held, event.x, event.y, event.modifiers)
            }
            onReleased: event => {
                root.report("release", held, event.x, event.y, event.modifiers)
                held = 3
            }
            onCanceled: {
                if (held !== 3) root.report("release", held, mouseX, mouseY, 0)
                held = 3
            }
            onPositionChanged: event => {
                if (root.tracking >= 1002 && !(event.modifiers & Qt.ShiftModifier))
                    root.report("move", held, event.x, event.y, event.modifiers)
            }
            onWheel: event => {
                root.wheelDelta += Math.abs(event.angleDelta.y) === 120 ? event.angleDelta.y / 120
                    : event.pixelDelta.y ? event.pixelDelta.y / metrics.rowHeight : event.angleDelta.y / 40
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
    ImpulseText {
        anchors.centerIn: parent
        color: Impulse.muted
        visible: !root.committed || root.ended
        text: !root.committed ? Translation.tr("Save to start a shell")
            : root.missing ? Translation.tr("Install tmux to use the terminal") : Translation.tr("Session closed")
    }
}
