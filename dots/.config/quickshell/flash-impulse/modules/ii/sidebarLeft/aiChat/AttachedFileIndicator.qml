pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.modules.common
import qs.modules.common.widgets
import qs.services

// A recycled message only reads metadata already saved with it. Never launch
// file or ImageMagick for history rows, and never fetch a remote preview.
Rectangle {
    id: root
    signal remove()
    property bool canRemove: true
    property string filePath: ""
    property string mimeType: ""
    readonly property bool shown: !!filePath
    readonly property bool reading: canRemove && Ai.attachmentEncoding
    readonly property bool isImage: mimeType.startsWith("image/")
        || (!mimeType && /\.(png|webp|jpe?g|bmp|gif|avif)$/i.test(filePath))
    readonly property string path: filePath.startsWith("file://") ? filePath.substring(7) : filePath
    readonly property string uri: path.startsWith("/") ? "file://" + path.split("/").map(encodeURIComponent).join("/") : ""
    readonly property bool expanded: !canRemove && preview.status === Image.Ready
    readonly property string typeLabel: reading ? Translation.tr("Reading file…")
        : canRemove && Ai.pendingFileTruncated ? Translation.tr("First 100 KB of text")
        : mimeType || Translation.tr("File")
    radius: Impulse.controlRadius
    color: canRemove ? Impulse.raised : Impulse.card
    implicitHeight: expanded ? Math.min(188, preview.implicitHeight) + 52 : 48
    visible: shown
    clip: true
    property real entry: 1
    opacity: entry
    transform: Translate { y: (1 - root.entry) * 5 }
    onShownChanged: if (shown && canRemove) reveal.restart()
    ImpulseMove { id: reveal; target: root; property: "entry"; from: 0; to: 1; time: 160 }

    ClippingRectangle {
        id: clipper
        x: Impulse.iconGap
        y: Impulse.iconGap
        width: root.expanded ? parent.width - 2 * x : 36
        height: root.expanded ? parent.height - 52 : 36
        radius: Impulse.smallRadius
        color: Impulse.field
        Image {
            id: preview
            anchors.fill: parent
            asynchronous: true
            cache: false
            sourceSize: root.canRemove ? Qt.size(96, 96) : Qt.size(800, 376)
            source: root.isImage && !root.reading ? root.uri : ""
            fillMode: root.canRemove ? Image.PreserveAspectCrop : Image.PreserveAspectFit
            opacity: status === Image.Ready ? 1 : 0
            Behavior on opacity { ImpulseMove { time: 150 } }
        }
        MaterialSymbol {
            anchors.centerIn: parent
            visible: preview.status !== Image.Ready
            iconSize: 20
            color: Impulse.accent
            text: root.reading ? "hourglass_top" : root.isImage ? "image"
                : root.mimeType === "application/pdf" ? "picture_as_pdf"
                : root.mimeType.startsWith("audio/") ? "music_note"
                : root.mimeType.startsWith("video/") ? "movie" : "description"
            animateChange: true
        }
    }
    RowLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: root.expanded ? Impulse.controlInset : 52
        anchors.rightMargin: Impulse.tightGap
        height: root.expanded ? 44 : 48
        spacing: Impulse.tightGap
        ImpulseButton {
            id: file
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            implicitHeight: Impulse.rowHeight
            Accessible.name: Translation.tr("Copy file path")
            onClicked: {
                Quickshell.clipboardText = root.path
                copied.restart()
            }
            Timer { id: copied; interval: 1250 }
            contentItem: ColumnLayout {
                spacing: 0
                ImpulseText {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    elide: Text.ElideMiddle
                    text: root.path.split("/").pop()
                    weight: 620
                }
                ImpulseText {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    font.pixelSize: 12
                    color: copied.running ? Impulse.accent : Impulse.muted
                    text: copied.running ? Translation.tr("Path copied") : root.typeLabel
                    animateChange: true
                }
            }
            StyledToolTip { text: root.path }
        }
        ChatIcon {
            visible: root.canRemove
            hint: Translation.tr("Remove attachment")
            symbol: "close"
            onClicked: root.remove()
        }
    }
}
