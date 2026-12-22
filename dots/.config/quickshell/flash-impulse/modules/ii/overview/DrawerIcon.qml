pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.modules.common
import qs.modules.common.widgets

Item {
    id: root
    required property var app
    readonly property bool folder: !!app?.members

    component AppImage: Item {
        id: icon
        required property var model
        readonly property string iconName: model?.entry?.icon ?? ""
        readonly property string path: {
            if (iconName.startsWith("/")) return "file://" + iconName
            if (iconName.startsWith("file:")) return iconName
            if (iconName && iconName !== "image-missing") {
                const path = Quickshell.iconPath(iconName, true)
                if (path) return path
            }
            return model?.id ? Quickshell.iconPath(model.id, true) : ""
        }

        Image {
            id: image
            anchors.fill: parent
            source: width > 0 ? icon.path : ""
            // As in StyledImage, QIcon theme lookups belong on the GUI thread.
            asynchronous: !icon.path.startsWith("image://icon/")
            sourceSize: Qt.size(width, width)
            fillMode: Image.PreserveAspectFit
            smooth: true
        }
        Rectangle {
            id: monogram
            anchors.centerIn: parent
            width: parent.width * 0.88
            height: width
            visible: image.status === Image.Null || image.status === Image.Error
            radius: width * 0.23
            readonly property int seed: (icon.model?.name ?? "").split("").reduce((n,c) => (n * 31 + c.charCodeAt(0)) % 360, 0)
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.hsla(monogram.seed / 360, 0.52, 0.58, 1) }
                GradientStop { position: 1; color: Qt.hsla(monogram.seed / 360, 0.55, 0.36, 1) }
            }
            StyledText {
                anchors.centerIn: parent
                text: Array.from(icon.model?.name ?? "")[0]?.toUpperCase() ?? ""
                textFormat: Text.PlainText
                color: "white"
                font.pixelSize: Math.max(8, Math.round(parent.width * 0.52))
                font.weight: Font.DemiBold
            }
        }
    }

    Loader {
        anchors.fill: parent
        active: !root.folder
        sourceComponent: AppImage { model: root.app }
    }

    Loader {
        anchors.fill: parent
        active: root.folder
        sourceComponent: Rectangle {
            color: "#38ffffff"
            radius: width * 0.24
            border.width: 1
            border.color: "#46ffffff"
            Grid {
                width: parent.width * 0.8
                x: (parent.width - width) / 2
                y: x
                columns: (root.app?.members?.length ?? 0) <= 4 ? 2 : 3
                spacing: width * 0.04
                Repeater {
                    model: root.app?.members?.slice(0, 9) ?? []
                    delegate: AppImage {
                        required property var modelData
                        model: modelData
                        width: parent.width * (parent.columns === 2 ? 0.48 : 0.306)
                        height: width
                    }
                }
            }
        }
    }
}
