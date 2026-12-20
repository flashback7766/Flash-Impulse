pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Qt5Compat.GraphicalEffects
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.utils
import qs.modules.common.widgets
import qs.modules.ii.overlay

StyledOverlayWidget {
    id: root
    showClickabilityButton: false
    resizable: false
    clickthrough: true

    property string imageSource: Config.options.overlay.floatingImage.imageSource
    readonly property var prefs: Config.options.overlay.floatingImage
    property real preview: prefs.scale
    readonly property real scaleFactor: pinch.active || commit.running ? preview : prefs.scale
    // Track fingers directly. Persist a single final value per gesture and
    // reuse the existing texture instead of decoding the file on every frame.
    Timer {
        id: commit
        interval: 180
        onTriggered: root.prefs.scale = root.preview
    }
    property int imageWidth: 0
    property int imageHeight: 0

    // Override to always save 0 size
    function savePosition(xPos = root.x, yPos = root.y, width = 0, height = 0) {
        root.persistentStateEntry.x = Math.round(xPos);
        root.persistentStateEntry.y = Math.round(yPos);
        root.persistentStateEntry.width = 0
        root.persistentStateEntry.height = 0
    }

    onImageSourceChanged: {
        imageDownloader.running = false;
        imageDownloader.sourceUrl = root.imageSource;
        imageDownloader.filePath = Qt.resolvedUrl(Directories.tempImages + "/" + Qt.md5(root.imageSource))
        imageDownloader.running = true;
    }
    onScaleFactorChanged: {
        setSize();
    }

    function setSize() {
        bg.implicitWidth = root.imageWidth * root.scaleFactor;
        bg.implicitHeight = root.imageHeight * root.scaleFactor;
    }

    contentItem: OverlayBackground {
        id: bg
        color: ColorUtils.transparentize(Appearance.colors.colLayer2Base, root.actuallyPinned ? 1 : 0)
        radius: root.contentRadius

        WheelSteps {
            id: steps
            onStepped: direction => {
                const next = Math.max(0.05, Math.min(5, root.scaleFactor - direction * 0.1))
                root.preview = Math.round(next * 100) / 100
                commit.restart()
            }
        }
        WheelHandler {
            target: null
            enabled: !pinch.active
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => steps.scroll(event)
        }
        PinchHandler {
            id: pinch
            target: null
            rotationAxis.enabled: false
            property real initial
            onActiveChanged: {
                if (active) {
                    initial = commit.running ? root.preview : root.prefs.scale
                    root.preview = initial
                    commit.stop()
                } else root.prefs.scale = root.preview
            }
            onScaleChanged: if (active && activeScale > 0)
                root.preview = Math.min(5, Math.max(0.05, initial * activeScale))
        }

        layer.enabled: true
        layer.effect: OpacityMask {
            maskSource: Rectangle {
                width: bg.width
                height: bg.height
                radius: bg.radius
            }
        }

        AnimatedImage {
            id: animatedImage
            anchors.centerIn: parent
            width: root.imageWidth * root.scaleFactor
            height: root.imageHeight * root.scaleFactor
            sourceSize: {
                const dpr = (QsWindow.window as QsWindow)?.devicePixelRatio ?? 1;
                // Upscaling beyond native resolution adds no detail.
                const factor = Math.min(1, root.prefs.scale * dpr)
                return Qt.size(root.imageWidth * factor, root.imageHeight * factor)
            }

            playing: visible && root.open && root.Window.window?.visible === true
            asynchronous: true
            source: ""

            ImageDownloaderProcess {
                id: imageDownloader
                filePath: Qt.resolvedUrl(Directories.tempImages + "/" + Qt.md5(root.imageSource))
                sourceUrl: root.imageSource

                onDone: (path, width, height) => {
                    root.imageWidth = width;
                    root.imageHeight = height;
                    root.setSize();
                    animatedImage.source = path;
                }
            }
        }
    }
}
