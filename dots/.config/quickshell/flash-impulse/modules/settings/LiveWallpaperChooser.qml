pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.services
import qs.modules.common
import qs.modules.common.widgets

ColumnLayout {
    Layout.fillWidth: true
    spacing: Impulse.tightGap
    ConfigSwitch {
        buttonIcon: "landscape"
        text: WallpaperSource.sites.length ? Translation.tr("Interactive wallpaper") : Translation.tr("Interactive Orbit wallpaper")
        checked: Config.options.background.interactive
        onClicked: Config.options.background.interactive = checked
        StyledToolTip {
            text: Translation.tr("Animate the built-in wallpapers on the desktop, lock screen and AOD.")
        }
    }

    GridLayout {
        id: gallery
        visible: WallpaperSource.live && WallpaperSource.sites.length > 0
        Layout.fillWidth: true
        Layout.bottomMargin: Impulse.gap
        columns: width >= 540 ? 6 : width >= 265 ? 3 : 2
        rowSpacing: Impulse.iconGap
        columnSpacing: Impulse.iconGap
        Repeater {
            model: gallery.visible ? WallpaperSource.sites.length + 1 : 0
            delegate: ImpulseButton {
                id: choice
                required property int index
                readonly property string label: index ? Translation.tr("Moon %1").arg(index) : "Orbit"
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.preferredHeight: Math.round(Math.max(74, Math.min(116, width * 0.66)))
                toggled: WallpaperSource.moon ? WallpaperSource.moonSite === index : index === 0
                Accessible.name: label
                Accessible.role: Accessible.RadioButton
                Accessible.checked: toggled
                onClicked: Config.options.background.moonSite = index
                ClippingRectangle {
                    anchors.fill: parent
                    anchors.margins: 3
                    radius: Impulse.smallRadius
                    color: Impulse.field
                    Image {
                        anchors.fill: parent
                        fillMode: Image.PreserveAspectCrop
                        source: choice.index ? WallpaperSource.moonPreview(choice.index) : WallpaperSource.safePath
                        sourceSize.width: 410
                        asynchronous: true
                        scale: choice.down ? 1 : choice.hovered ? 1.055 : 1.01
                        Behavior on scale { ImpulseMove { time: 240 } }
                    }
                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            GradientStop { position: 0.12; color: "transparent" }
                            GradientStop { position: 1; color: "#cf0b0d12" }
                        }
                    }
                    ImpulseText {
                        anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter; bottomMargin: 7 }
                        text: choice.label
                        color: "white"
                        weight: 640
                        font.pixelSize: 13
                    }
                    Rectangle {
                        anchors { right: parent.right; top: parent.top; margins: Impulse.iconGap }
                        width: 20
                        height: width
                        radius: width / 2
                        color: Impulse.warm
                        opacity: choice.toggled ? 1 : 0
                        scale: 0.72 + 0.28 * opacity
                        Behavior on opacity { ImpulseMove { time: 180 } }
                        MaterialSymbol { anchors.centerIn: parent; text: "check"; iconSize: 16; color: Impulse.warmInk }
                    }
                }
                Rectangle {
                    anchors.fill: parent
                    color: "transparent"
                    radius: Impulse.controlRadius
                    border.color: Impulse.accent
                    border.width: 2
                    opacity: choice.toggled ? 1 : 0
                    Behavior on opacity { ImpulseMove { time: 165 } }
                }
            }
        }
    }
}
