pragma ComponentBehavior: Bound

import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import org.kde.syntaxhighlighting

ColumnLayout {
    id: root
    property bool editing: false
    property bool renderMarkdown: true
    property bool enableMouseSelection: false
    property var segmentContent: ({})
    property var segmentLang: "txt"
    property string segmentFilename: ""
    property var messageData: {}
    property var displayLang: segmentLang

    readonly property int codeFontSize: 14
    readonly property int lineCount: String(root.segmentContent ?? "").split("\n").length
    property int collapseThreshold: 22
    readonly property bool collapsible: root.lineCount > root.collapseThreshold
    // Folded only once the answer is finished — collapsing a snippet mid-stream
    // hides the very thing you're watching arrive. Toggling replaces this
    // binding, so a block you opened by hand stays open.
    property bool collapsed: root.collapsible && (root.messageData?.done ?? false)
    // Off by default: code reads better with its original line breaks, and the
    // horizontal scrollbar is there for the occasional long line.
    property bool wrapCode: false

    readonly property real lineHeight: Math.round(root.codeFontSize * 1.35)
    readonly property real collapsedHeight: root.lineHeight * root.collapseThreshold

    readonly property string languageLabel: {
        if (!root.displayLang) return "plain";
        // KSyntaxHighlighting answers "None" for anything it doesn't know
        // (ini, toml, conf, ...) — showing the fence's own language beats
        // labelling a perfectly good snippet "None".
        const known = Repository.definitionForName(root.displayLang)?.name;
        return (known && known !== "None") ? known : root.displayLang;
    }

    property real codeBlockBackgroundRounding: Impulse.cardRadius
    property real codeBlockHeaderPadding: 10
    property real codeBlockComponentSpacing: 0

    Layout.fillWidth: true
    spacing: root.codeBlockComponentSpacing

    Rectangle { // Header bar
        id: codeBlockHeader
        Layout.fillWidth: true
        topLeftRadius: root.codeBlockBackgroundRounding
        topRightRadius: root.codeBlockBackgroundRounding
        bottomLeftRadius: 0
        bottomRightRadius: 0
        color: Impulse.surface
        implicitHeight: 36

        RowLayout {
            id: codeBlockTitleBarRowLayout
            anchors.fill: parent
            anchors.leftMargin: root.codeBlockHeaderPadding
            anchors.rightMargin: root.codeBlockHeaderPadding
            spacing: Impulse.tightGap

            MaterialSymbol {
                Layout.alignment: Qt.AlignVCenter
                visible: root.segmentFilename.length > 0
                iconSize: 16
                color: Impulse.muted
                text: "description"
            }

            StyledText {
                id: codeBlockTitle
                Layout.alignment: Qt.AlignVCenter
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                font.pixelSize: 13
                font.weight: root.segmentFilename.length > 0 ? Font.DemiBold : Font.Medium
                color: root.segmentFilename.length > 0 ? Impulse.ink : Impulse.muted
                elide: root.segmentFilename.length > 0 ? Text.ElideLeft : Text.ElideRight
                maximumLineCount: 1
                text: root.segmentFilename.length > 0 ? root.segmentFilename : root.languageLabel
            }

            StyledText { // Language, once the title is taken by a file name
                visible: root.segmentFilename.length > 0 && codeBlockHeader.width >= 340
                Layout.maximumWidth: 72
                Layout.alignment: Qt.AlignVCenter
                font.pixelSize: 13
                color: Impulse.muted
                elide: Text.ElideRight
                maximumLineCount: 1
                text: root.languageLabel
            }

            StyledText {
                visible: root.collapsed && codeBlockHeader.width >= 340
                Layout.maximumWidth: 64
                Layout.alignment: Qt.AlignVCenter
                font.pixelSize: 13
                color: Impulse.muted
                elide: Text.ElideRight
                maximumLineCount: 1
                text: Translation.tr("%1 lines").arg(root.lineCount)
            }

            RowLayout {
                spacing: Impulse.textGap
                AiMessageControlButton {
                    id: wrapButton
                    implicitWidth: 36
                    implicitHeight: 36
                    activated: root.wrapCode
                    buttonIcon: "wrap_text"
                    onClicked: root.wrapCode = !root.wrapCode
                    StyledToolTip {
                        text: root.wrapCode ? Translation.tr("Don't wrap long lines") : Translation.tr("Wrap long lines")
                    }
                }
                AiMessageControlButton {
                    id: collapseButton
                    implicitWidth: 36
                    implicitHeight: 36
                    visible: root.collapsible
                    buttonIcon: root.collapsed ? "unfold_more" : "unfold_less"
                    onClicked: root.collapsed = !root.collapsed
                    StyledToolTip {
                        text: root.collapsed ? Translation.tr("Expand") : Translation.tr("Collapse")
                    }
                }
                AiMessageControlButton {
                    id: copyCodeButton
                    implicitWidth: 36
                    implicitHeight: 36
                    buttonIcon: activated ? "inventory" : "content_copy"
                    onClicked: {
                        Quickshell.clipboardText = root.segmentContent
                        copyCodeButton.activated = true
                        copyIconTimer.restart()
                    }
                    Timer {
                        id: copyIconTimer
                        interval: 1500
                        repeat: false
                        onTriggered: copyCodeButton.activated = false
                    }
                    StyledToolTip { text: Translation.tr("Copy code") }
                }
                AiMessageControlButton {
                    id: saveCodeButton
                    implicitWidth: 36
                    implicitHeight: 36
                    buttonIcon: activated ? "check" : "save"
                    enabled: !saveSnippet.running && (root.messageData?.done ?? true)
                    onClicked: {
                        const name = root.segmentFilename || ("code." + (root.segmentLang || "txt"))
                        saveSnippet.command = ["python3", Quickshell.shellPath("scripts/ai/save_snippet.py"),
                            FileUtils.trimFileProtocol(Directories.downloads), name.replace(/\\/g, "/").split("/").pop().slice(0, 256)]
                        saveSnippet.stdinEnabled = true
                        saveSnippet.running = true
                    }
                    Process {
                        id: saveSnippet
                        onRunningChanged: if (running) {
                            write(String(root.segmentContent))
                            stdinEnabled = false
                        }
                        stdout: StdioCollector {
                            onStreamFinished: {
                                const target = text.trim()
                                saveCodeButton.activated = !!target
                                saveIconTimer.restart()
                                Quickshell.execDetached(["notify-send", "-a", "Flash-Impulse",
                                    target ? Translation.tr("Code saved to file") : Translation.tr("Could not save the code"),
                                    target ? Translation.tr("Saved to %1").arg(target) : Translation.tr("Check your Downloads folder")])
                            }
                        }
                    }
                    Timer {
                        id: saveIconTimer
                        interval: 1500
                        repeat: false
                        onTriggered: saveCodeButton.activated = false
                    }
                    StyledToolTip { text: Translation.tr("Save to Downloads") }
                }
            }
        }
    }

    Item { // Body, clipped while collapsed
        id: bodyClip
        Layout.fillWidth: true
        clip: true
        implicitHeight: root.collapsed
            ? Math.min(codeBodyLoader.implicitHeight, root.collapsedHeight)
            : codeBodyLoader.implicitHeight

        Behavior on implicitHeight {
            ImpulseMove { time: 175 }
        }

        // Use a Loader to ensure proper layout (fixes 'invisible code' bug)
        Loader {
            id: codeBodyLoader
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top

            sourceComponent: RowLayout {
                spacing: 0

                Rectangle { // Line numbers
                    implicitWidth: 38
                    implicitHeight: lineNumberColumnLayout.implicitHeight
                    Layout.fillHeight: true
                    Layout.fillWidth: false
                    topLeftRadius: 0
                    bottomLeftRadius: root.codeBlockBackgroundRounding
                    topRightRadius: 0
                    bottomRightRadius: 0
                    color: Impulse.card

                    Rectangle { // Gutter separator
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: 1
                        color: Impulse.line
                    }

                    ColumnLayout {
                        id: lineNumberColumnLayout
                        anchors {
                            left: parent.left
                            right: parent.right
                            rightMargin: 8
                            top: parent.top
                            topMargin: 8
                        }
                        spacing: 0
                        Repeater {
                            // Wrapped lines make the gutter drift out of step with the
                            // code, so it only numbers when the text isn't wrapping.
                            model: root.wrapCode ? 0 : codeTextArea.text.split("\n").length
                            Text {
                                required property int index
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignRight
                                font.family: Appearance.font.family.monospace
                                font.pixelSize: root.codeFontSize
                                color: Impulse.muted
                                horizontalAlignment: Text.AlignRight
                                text: index + 1
                            }
                        }
                    }
                }

                Rectangle { // Code background
                    Layout.fillWidth: true
                    topLeftRadius: 0
                    bottomLeftRadius: 0
                    topRightRadius: 0
                    bottomRightRadius: root.codeBlockBackgroundRounding
                    color: Impulse.card
                    implicitHeight: codeColumnLayout.implicitHeight

                    ColumnLayout {
                        id: codeColumnLayout
                        anchors.fill: parent
                        spacing: 0
                        ScrollView {
                            id: codeScrollView
                            Layout.fillWidth: true
                            implicitWidth: parent.width
                            implicitHeight: codeTextArea.implicitHeight + 2
                            contentWidth: codeTextArea.width - 1
                            clip: true

                            MouseArea {
                                anchors.fill: parent
                                acceptedButtons: Qt.NoButton
                                onWheel: (event) => {
                                    if (event.angleDelta.y !== 0) {
                                        event.accepted = false;
                                    }
                                }
                            }

                            ScrollBar.vertical.policy: ScrollBar.AlwaysOff
                            ScrollBar.horizontal: ScrollBar {
                                anchors.bottom: parent.bottom
                                anchors.left: parent.left
                                anchors.right: parent.right
                                padding: 1
                                policy: root.wrapCode ? ScrollBar.AlwaysOff : ScrollBar.AsNeeded
                                opacity: visualSize == 1 ? 0 : 1
                                visible: opacity > 0
                                Behavior on opacity {
                                    NumberAnimation {
                                        duration: Appearance.animation.elementMoveFast.duration
                                        easing.type: Appearance.animation.elementMoveFast.type
                                        easing.bezierCurve: Appearance.animation.elementMoveFast.bezierCurve
                                    }
                                }
                                contentItem: Rectangle {
                                    implicitHeight: 4
                                    radius: Impulse.controlRadius
                                    color: Qt.alpha(Impulse.muted, 0.6)
                                }
                            }

                            TextArea {
                                id: codeTextArea
                                Layout.fillWidth: true
                                // The block already paints its own surface; the
                                // control's default background sat on top of it and
                                // showed as a second panel on a dark theme.
                                background: null
                                padding: 0
                                leftPadding: 10
                                rightPadding: 10
                                topPadding: 8
                                bottomPadding: 8
                                readOnly: !root.editing
                                selectByMouse: root.enableMouseSelection || root.editing
                                renderType: Text.NativeRendering
                                font.family: Appearance.font.family.monospace
                                font.hintingPreference: Font.PreferNoHinting
                                font.pixelSize: root.codeFontSize
                                horizontalAlignment: TextEdit.AlignLeft
                                selectedTextColor: Impulse.ink
                                selectionColor: Qt.alpha(Impulse.blue, Impulse.dark ? 0.35 : 0.22)
                                color: Impulse.ink
                                palette.text: Impulse.ink
                                palette.link: Impulse.blue
                                wrapMode: root.wrapCode ? TextEdit.WrapAnywhere : TextEdit.NoWrap
                                text: root.segmentContent
                                onTextChanged: if (root.editing) root.segmentContent = text

                                Keys.onPressed: (event) => {
                                    if (root.editing && event.key === Qt.Key_Tab) {
                                        const cursor = codeTextArea.cursorPosition;
                                        codeTextArea.insert(cursor, "    ");
                                        codeTextArea.cursorPosition = cursor + 4;
                                        event.accepted = true;
                                    } else if ((event.key === Qt.Key_C) && event.modifiers == Qt.ControlModifier) {
                                        codeTextArea.copy();
                                        event.accepted = true;
                                    }
                                }

                                SyntaxHighlighter {
                                    id: highlighter
                                    textEdit: codeTextArea
                                    repository: Repository
                                    definition: Repository.definitionForName(root.displayLang || "plaintext")
                                    theme: Impulse.dark ? Appearance.syntaxHighlightingTheme : "Breeze Light"
                                }
                            }
                        }
                    }
                }
            }
        }

        Rectangle { // Fade over the cut, so a collapsed block doesn't look truncated by accident
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 36
            bottomLeftRadius: root.codeBlockBackgroundRounding
            bottomRightRadius: root.codeBlockBackgroundRounding
            visible: root.collapsed
            gradient: Gradient {
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 1.0; color: Impulse.card }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.collapsed = false
            }
        }
    }
}
