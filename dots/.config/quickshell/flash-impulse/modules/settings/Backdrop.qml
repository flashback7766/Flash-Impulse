pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets

ClippingRectangle {
    id: preview
    implicitHeight: 208
    Layout.fillWidth: true
    color: Impulse.surface
    radius: Impulse.cardRadius
    readonly property string path: Config.options.background.wallpaperPath
    readonly property string stock: FileUtils.trimFileProtocol(Quickshell.shellPath(
        Impulse.dark ? "assets/images/default_wallpaper_dark.png" : "assets/images/default_wallpaper.png"))
    readonly property bool isStock: FileUtils.trimFileProtocol(path) === stock
    readonly property bool video: /\.(mp4|webm|mkv|avi|mov)$/i.test(path)
    Image {
        anchors.fill: parent
        source: WallpaperSource.moon ? WallpaperSource.moonPreview(WallpaperSource.moonSite)
            : (preview.video ? Config.options.background.thumbnailPath : preview.path) || preview.stock
        fillMode: Image.PreserveAspectCrop
        sourceSize.width: WallpaperSource.moon ? 640 : 1120
        asynchronous: true
        retainWhileLoading: true
    }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.2; color: "transparent" }
            GradientStop { position: 1; color: "#b8090b0d" }
        }
    }
    RowLayout {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 19 }
        spacing: Impulse.gap
        ColumnLayout {
            Layout.fillWidth: true
            spacing: Impulse.tightGap
            ImpulseText {
                Layout.fillWidth: true
                text: Translation.tr("Wallpaper")
                color: "#ffffff"
                font.pixelSize: 20
                weight: 670
            }
            ImpulseText {
                Layout.fillWidth: true
                text: WallpaperSource.moon ? Translation.tr("Moon %1").arg(WallpaperSource.moonSite)
                    : preview.isStock ? "Flash-Impulse" : preview.path.split("/").pop()
                color: "#e8ffffff"
                font.pixelSize: 13
            }
        }
        ImpulseButton {
            implicitWidth: Impulse.controlHeight
            implicitHeight: Impulse.controlHeight
            visible: !preview.isStock
            Accessible.name: Translation.tr("Restore default wallpaper")
            colBackground: Qt.alpha(Impulse.base, 0.65)
            colBackgroundHover: Qt.alpha(Impulse.base, 0.88)
            onClicked: Quickshell.execDetached([Directories.wallpaperSwitchScriptPath,
                "--mode", Impulse.dark ? "dark" : "light", "--image", preview.stock])
            MaterialSymbol { anchors.centerIn: parent; text: "restart_alt"; color: Impulse.ink; iconSize: 19 }
            StyledToolTip { text: Translation.tr("Restore default wallpaper") }
        }
        ImpulseButton {
            implicitWidth: choose.implicitWidth + 26
            implicitHeight: Impulse.controlHeight
            colBackground: Impulse.base
            colBackgroundHover: Impulse.raised
            Accessible.name: Translation.tr("Choose file")
            onClicked: Quickshell.execDetached([Directories.wallpaperSwitchScriptPath])
            RowLayout {
                id: choose
                anchors.centerIn: parent
                spacing: Impulse.gap
                MaterialSymbol { text: "image"; iconSize: 17; color: Impulse.ink }
                ImpulseText { text: Translation.tr("Choose file"); color: Impulse.ink; weight: 640; font.pixelSize: 13 }
            }
        }
    }
}
