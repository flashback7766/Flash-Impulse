import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import qs.services
import QtQuick
import Quickshell.Bluetooth
import QtQuick.Layouts

DialogListItem {
    id: root
    required property var device
    property bool inlineList: false
    readonly property color rowInk: inlineList ? (device?.connected ? Impulse.blue : Impulse.ink) : Appearance.colors.colOnSurfaceVariant
    readonly property bool connecting: device?.state === BluetoothDeviceState.Connecting
    readonly property bool disconnecting: device?.state === BluetoothDeviceState.Disconnecting
    readonly property bool busy: connecting || disconnecting || !!device?.pairing
    readonly property string progress: device?.pairing ? Translation.tr("Pairing…")
        : connecting ? Translation.tr("Connecting…") : Translation.tr("Disconnecting…")
    property bool expanded: false
    pointingHandCursor: !expanded

    onClicked: expanded = !expanded
    holdForMenu: true
    altAction: () => expanded = !expanded
    
    component ActionButton: DialogButton {
        colBackground: Appearance.colors.colPrimary
        colBackgroundHover: Appearance.colors.colPrimaryHover
        colRipple: Appearance.colors.colPrimaryActive
        colText: Appearance.colors.colOnPrimary
    }

    contentItem: ColumnLayout {
        anchors {
            fill: parent
            topMargin: root.verticalPadding
            leftMargin: root.horizontalPadding
            rightMargin: root.horizontalPadding
        }
        spacing: 0

        RowLayout {
            // Name
            spacing: Impulse.gap

            MaterialSymbol {
                iconSize: Appearance.font.pixelSize.larger
                text: Icons.getBluetoothDeviceMaterialSymbol(root.device?.icon || "")
                color: root.rowInk
            }

            ColumnLayout {
                spacing: Impulse.textGap
                Layout.fillWidth: true
                ImpulseText {
                    Layout.fillWidth: true
                    font.pixelSize: root.inlineList ? 15 : Appearance.font.pixelSize.small
                    weight: root.inlineList ? 630 : 450
                    color: root.rowInk
                    elide: Text.ElideRight
                    text: root.device?.name || Translation.tr("Unknown device")
                    textFormat: Text.PlainText
                }
                StyledText {
                    visible: root.busy || !!root.device?.connected || !!root.device?.paired
                    Layout.fillWidth: true
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    color: root.inlineList ? Impulse.muted : Appearance.colors.colSubtext
                    elide: Text.ElideRight
                    text: {
                        if (root.busy) return root.progress;
                        let statusText = root.device?.connected ? Translation.tr("Connected") : Translation.tr("Paired");
                        if (!root.device?.batteryAvailable) return statusText;
                        statusText += ` • ${Math.round(root.device?.battery * 100)}%`;
                        return statusText;
                    }
                }
            }

            MaterialSymbol {
                text: "keyboard_arrow_down"
                iconSize: Appearance.font.pixelSize.larger
                color: root.inlineList ? Impulse.muted : Appearance.colors.colOnLayer3
                rotation: root.expanded ? 180 : 0
                Behavior on rotation {
                    animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                }
            }
        }

        // The chevron above already turns over; the row it reveals used to just
        // be there, which made the two halves of the same gesture look like
        // different events. It slides down out of the header instead.
        Item {
            Layout.fillWidth: true
            clip: true
            implicitHeight: root.expanded ? deviceActionsRow.implicitHeight + 8 : 0
            visible: implicitHeight > 0
            opacity: root.expanded ? 1 : 0
            Behavior on implicitHeight {
                animation: Appearance.animation.elementMove.numberAnimation.createObject(this)
            }
            Behavior on opacity {
                animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
            }

        RowLayout {
            id: deviceActionsRow
            enabled: !!root.device && !root.busy
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
            }
            Item {
                Layout.fillWidth: true
            }
            ActionButton {
                readonly property bool p: root.device?.paired ?? false
                colBackground: p ? Appearance.colors.colError : ColorUtils.transparentize(Appearance.colors.colLayer3, 1)
                colBackgroundHover: p ? Appearance.colors.colErrorHover : ColorUtils.transparentize(Appearance.colors.colLayer3, 1)
                colRipple: p ? Appearance.colors.colErrorActive : Appearance.colors.colLayer3Hover
                colText: p ? Appearance.colors.colOnError : Appearance.colors.colPrimary

                buttonText: p ? Translation.tr("Forget") : Translation.tr("Pair")
                onClicked: {
                    if (root.device?.paired) {
                        root.device?.forget();
                    } else {
                        root.device?.pair();
                    }
                }
            }
            ActionButton {
                buttonText: root.busy ? root.progress : root.device?.connected ? Translation.tr("Disconnect") : Translation.tr("Connect")

                onClicked: {
                    if (!root.device || root.busy) return;
                    if (root.device.connected) {
                        root.device.disconnect();
                    } else {
                        root.device.connect();
                    }
                }
            }
        }
        }
        Item {
            Layout.fillHeight: true
        }
    }
}
