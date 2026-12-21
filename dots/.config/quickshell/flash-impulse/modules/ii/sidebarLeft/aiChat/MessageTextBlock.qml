pragma ComponentBehavior: Bound

import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland

ColumnLayout {
    id: root
    // These are needed on the parent loader
    property bool editing: false
    property bool renderMarkdown: true
    property bool enableMouseSelection: false
    property var segmentContent: ({})
    property var messageData: {}
    property bool done: true
    property bool forceDisableChunkSplitting: false

    property list<string> renderedLatexHashes: []
    property string renderedSegmentContent: ""
    readonly property string shownText: renderMarkdown ? renderedSegmentContent : String(segmentContent ?? "")
    property bool fadeChunkSplitting: renderMarkdown && !forceDisableChunkSplitting && !editing && !/\n\|/.test(shownText) && Config.options.sidebar.ai.textFadeIn

    Layout.fillWidth: true

    Timer {
        id: renderTimer
        interval: 240
        repeat: false
        onTriggered: {
            renderLatex()
            for (const hash of renderedLatexHashes) {
                handleRenderedLatex(hash, true);
            }
        }
    }

    /**
     * True if a `$…$` span is plausibly maths rather than shell.
     *
     * A dollar in a terminal line is a prompt, not a delimiter, and taking
     * `$ which pacman … $ checkupdates` for an equation replaced both commands
     * with a broken image. TeX inline maths never opens or closes against
     * whitespace and never spans a blank line, which is enough to tell them
     * apart without trying to parse either.
     */
    function looksLikeMath(inner, after) {
        if (!inner || inner.length === 0) return false;
        if (/^\s|\s$/.test(inner)) return false;
        if (inner.indexOf("\n") !== -1) return false;
        // "$5 and $10" is money on both ends, not a span.
        if (/^\d/.test(after ?? "")) return false;
        return true;
    }

    function renderLatex() {
        if (!segmentContent) return;
        // Fenced and inline code first: a shell snippet is exactly where stray
        // dollars live, and it is never maths.
        const source = String(segmentContent);
        const masked = source
            .replace(/```[\s\S]*?(?:```|$)/g, m => " ".repeat(m.length))
            .replace(/`[^`\n]*`/g, m => " ".repeat(m.length));

        // Regex for $$...$$, $...$, \[...\], \(...\). We pass the full delimited
        // match to the renderer so the later content.replace(expression, image)
        // can find and substitute the original delimited substring back.
        let regex = /(\$\$([\s\S]+?)\$\$)|(\$([^\$]+?)\$)|(\\\[((?:.|\n)+?)\\\])|(\\\(([\s\S]+?)\\\))/g;
        let match;
        while ((match = regex.exec(masked)) !== null) {
            let expression = match[1] || match[3] || match[5] || match[7];
            // Only the single-dollar form is ambiguous; the rest are unmistakable.
            if (match[3] !== undefined
                && !root.looksLikeMath(match[4], masked.slice(regex.lastIndex, regex.lastIndex + 1))) {
                continue;
            }
            if (expression) {
                Qt.callLater(() => {
                    const [renderHash, isNew] = LatexRenderer.requestRender(expression.trim());
                    if (!renderedLatexHashes.includes(renderHash)) {
                        renderedLatexHashes.push(renderHash);
                    }
                });
            }
        }
    }

    function handleRenderedLatex(hash, force = false) {
        if (!renderedLatexHashes.includes(hash) && !force) return;
        const imagePath = LatexRenderer.renderedImagePaths[hash];
        const expression = LatexRenderer.processedExpressions[hash];
        // A render still in flight has no image yet; substituting "undefined"
        // here permanently corrupted the message. Wait for onRenderFinished.
        if (!imagePath || !expression) return;
        const markdownImage = `![latex](${imagePath})`;
        // `replace()` only touched the first copy of a repeated expression.
        renderedSegmentContent = String(renderedSegmentContent).split(expression).join(markdownImage);
    }

    onDoneChanged: if (done && renderMarkdown) renderTimer.restart()
    onSegmentContentChanged: {
        renderedSegmentContent = String(segmentContent ?? "")
        renderedLatexHashes = []
        if (renderMarkdown && /[$\\]/.test(renderedSegmentContent)) renderTimer.restart()
        else renderTimer.stop()
    }
    onRenderMarkdownChanged: if (renderMarkdown) renderTimer.restart()

    // When something finishes rendering
    // 1. Check if the hash is in the list
    // 2. If it is, replace the expression with the image path
    Connections {
        target: LatexRenderer
        function onRenderFinished(hash, imagePath) {
            const expression = LatexRenderer.processedExpressions[hash];
            // console.log("Render finished: " + hash + " " + expression);
            handleRenderedLatex(hash);
        }
    }

    spacing: 0
    Repeater {
        id: textLinesRepeater
        readonly property var lines: root.fadeChunkSplitting
            ? root.shownText.split(/\n\n|\n(?= {0,2}[-*])/g).filter(line => line.trim()) : [root.shownText]
        model: lines.length
        delegate: TextArea {
            id: textArea
            required property int index
            // Never hold back the last paragraph while its text is streaming.
            // A fade runs only once, when a new paragraph starts.
            Component.onCompleted: if (!root.done && root.fadeChunkSplitting && Impulse.motion) appear.start()
            ImpulseMove { id: appear; target: textArea; property: "opacity"; from: 0.28; to: 1; time: 155 }

            Layout.fillWidth: true
            // TextArea brings ~6px of padding of its own from the control style.
            // The user bubble is sized from a separate unwrapped measurement of
            // the same string, which can't see that padding — so a short question
            // got a bubble ~12px too narrow and "Спасибо!" wrapped mid-word.
            // TextArea draws a control background of its own. It happens to be
            // invisible against a light theme, which is why it went unnoticed —
            // on a dark one every paragraph sat in a visible box.
            background: null
            padding: 0
            leftPadding: 0
            rightPadding: 0
            topPadding: 0
            bottomPadding: 0
            readOnly: true
            selectByMouse: root.enableMouseSelection
            renderType: Text.NativeRendering
            font.family: Appearance.font.family.reading
            font.hintingPreference: Font.PreferNoHinting // Prevent weird bold text
            font.pixelSize: 15
            horizontalAlignment: TextEdit.AlignLeft
            selectedTextColor: Impulse.ink
            selectionColor: Qt.alpha(Impulse.blue, Impulse.dark ? 0.35 : 0.22)
            palette.text: Impulse.ink
            palette.link: Impulse.blue
            wrapMode: TextEdit.Wrap
            color: Impulse.ink
            textFormat: root.renderMarkdown ? TextEdit.MarkdownText : TextEdit.PlainText
            text: textLinesRepeater.lines[index] ?? ""


            onLinkActivated: (link) => {
                Qt.openUrlExternally(link)
                GlobalStates.sidebarLeftOpen = false
            }

            MouseArea { // Pointing hand for links
                anchors.fill: parent
                acceptedButtons: Qt.NoButton // Only for hover
                hoverEnabled: true
                cursorShape: parent.hoveredLink !== "" ? Qt.PointingHandCursor :
                    root.enableMouseSelection ? Qt.IBeamCursor : Qt.ArrowCursor
            }

        }
    }
}
