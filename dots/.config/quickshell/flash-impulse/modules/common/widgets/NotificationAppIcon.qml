import qs.modules.common
import qs.services
import qs.modules.common.functions
import Qt5Compat.GraphicalEffects
import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Notifications

Rectangle {
    id: root
    property var appIcon: ""
    readonly property string iconUrl: appIcon ? Quickshell.iconPath(String(appIcon), true) : ""
    property var summary: ""
    property var urgency: NotificationUrgency.Normal
    property bool isUrgent: urgency === NotificationUrgency.Critical
    property var image: ""
    property string failedSource: ""
    readonly property bool hasImage: !!image && image !== failedSource
    property real materialIconScale: 0.57
    property real appIconScale: 0.8
    property real smallAppIconScale: 0.49
    property real materialIconSize: implicitSize * materialIconScale
    property real appIconSize: implicitSize * appIconScale
    property real smallAppIconSize: implicitSize * smallAppIconScale

    property real implicitSize: 38
    implicitWidth: implicitSize
    implicitHeight: implicitSize
    radius: Impulse.controlRadius
    color: root.isUrgent ? Impulse.warmTint : Impulse.field
    border.width: 1
    border.color: root.isUrgent ? Impulse.accent : Impulse.line
    Loader {
        id: materialSymbolLoader
        active: !root.iconUrl && !root.hasImage
        anchors.fill: parent
        sourceComponent: MaterialSymbol {
            text: {
                const defaultIcon = NotificationUtils.findSuitableMaterialSymbol("")
                const guessedIcon = NotificationUtils.findSuitableMaterialSymbol(root.summary)
                return (root.urgency == NotificationUrgency.Critical && guessedIcon === defaultIcon) ?
                    "priority_high" : guessedIcon
            }
            anchors.fill: parent
            color: root.isUrgent ? Appearance.colors.colOnPrimaryContainer : Appearance.colors.colOnSecondaryContainer
            iconSize: root.materialIconSize
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }
    Loader {
        id: appIconLoader
        active: !root.hasImage && !!root.iconUrl
        anchors.centerIn: parent
        sourceComponent: IconImage {
            id: appIconImage
            implicitSize: root.appIconSize
            source: root.iconUrl
        }
    }
    Loader {
        id: notifImageLoader
        active: root.hasImage
        anchors.fill: parent
        sourceComponent: Item {
            anchors.fill: parent
            StyledImage {
                id: notifImage
                anchors.fill: parent
                readonly property int size: parent.width

                source: root.image
                onStatusChanged: {
                    if (status === Image.Error) root.failedSource = root.image;
                    if (status === Image.Ready) saveThumbnail.restart();
                }
                Timer {
                    id: saveThumbnail
                    interval: 160
                    onTriggered: {
                        if (notifImage.status === Image.Ready)
                            Notifications.cacheIcon(notifImage.source.toString(), notifImage);
                    }
                }
                fillMode: Image.PreserveAspectCrop
                cache: false
                antialiasing: true

                layer.enabled: true
                layer.effect: OpacityMask {
                    maskSource: Rectangle {
                        width: notifImage.size
                        height: notifImage.size
                        radius: root.radius
                    }
                }
            }
            Loader {
                id: notifImageAppIconLoader
                active: !!root.iconUrl
                anchors.bottom: parent.bottom
                anchors.right: parent.right
                sourceComponent: IconImage {
                    implicitSize: root.smallAppIconSize
                    source: root.iconUrl
                }
            }
        }
    }
}