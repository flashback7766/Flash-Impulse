pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import qs
import qs.services
import qs.services.network
import qs.modules.common
import qs.modules.common.models.quickToggles
import qs.modules.common.widgets
import qs.modules.ii.sidebarRight.wifiNetworks
import qs.modules.ii.sidebarRight.bluetoothDevices

ColumnLayout {
    id: root
    required property bool compact
    property string expanded: ""
    property var scanningAdapter: null
    spacing: 8

    function stopDiscovery() {
        if (scanningAdapter) scanningAdapter.discovering = false
        scanningAdapter = null
    }
    function reveal(kind) {
        expanded = expanded === kind ? "" : kind
        if (expanded === "wifi") {
            Network.enableWifi()
            Network.rescanWifi()
        } else if (expanded === "bt") {
            const adapter = Bluetooth.defaultAdapter
            if (!adapter) return
            adapter.enabled = true
            if (!adapter.discovering) {
                scanningAdapter = adapter
                adapter.discovering = true
            }
        }
    }
    onExpandedChanged: if (expanded !== "bt") stopDiscovery()
    Component.onDestruction: stopDiscovery()
    Connections {
        target: GlobalStates
        function onSidebarRightOpenChanged() {
            if (!GlobalStates.sidebarRightOpen) root.expanded = ""
        }
    }

    component Tile: Rectangle {
        id: tile
        required property QuickToggleModel model
        required property string kind
        readonly property bool wifi: kind === "wifi"
        readonly property color ink: !model.toggled ? Appearance.colors.colOnLayer1
            : wifi ? (root.compact ? Appearance.colors.colOnPrimary : Appearance.colors.colOnPrimaryContainer)
            : Appearance.colors.colOnTertiaryContainer
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: root.compact ? 74 : 68
        radius: 21
        color: !model.toggled ? Appearance.colors.colLayer1
            : wifi ? (root.compact ? Appearance.colors.colPrimary : Appearance.colors.colPrimaryContainer)
            : Appearance.colors.colTertiaryContainer
        enabled: model.available
        opacity: enabled ? 1 : 0.55

        RowLayout {
            anchors.fill: parent
            anchors.rightMargin: 8
            spacing: 0
            RippleButton {
                Layout.fillHeight: true
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                buttonRadius: tile.radius
                Accessible.name: tile.model.name
                onClicked: {
                    if (tile.kind === root.expanded) root.expanded = ""
                    tile.model.mainAction()
                }
                altAction: () => root.reveal(tile.kind)
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 4
                    spacing: 8
                    MaterialSymbol { text: tile.model.icon; color: tile.ink; iconSize: 22 }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        StyledText {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: tile.wifi && !Network.ethernet ? "Wi-Fi" : tile.model.name
                            font.pixelSize: 15
                            font.weight: Font.Bold
                            color: tile.ink
                        }
                        StyledText {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                            text: !tile.model.available ? Translation.tr("Unavailable") : tile.model.toggled ? tile.model.statusText || Translation.tr("On") : Translation.tr("Off")
                            font.pixelSize: 12
                            color: tile.ink
                        }
                    }
                }
            }
            PanelAction {
                implicitWidth: 29
                implicitHeight: 29
                ink: tile.ink
                colBackground: Qt.alpha(tile.ink, 0.08)
                symbol: root.expanded === tile.kind ? "expand_less" : "expand_more"
                hint: tile.wifi ? Translation.tr("Connect to Wi-Fi") : Translation.tr("Bluetooth devices")
                onClicked: root.reveal(tile.kind)
            }
        }
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 10
        Tile { kind: "wifi"; model: NetworkToggle {} }
        Tile { kind: "bt"; model: BluetoothToggle {} }
    }
    Rectangle {
        Layout.fillWidth: true
        visible: root.expanded !== ""
        implicitHeight: 185
        color: Appearance.colors.colLayer1
        radius: 20
        Loader {
            anchors.fill: parent
            anchors.margins: 8
            active: root.expanded !== ""
            sourceComponent: root.expanded === "wifi" ? networks : devices
            StyledText {
                visible: parent.item?.count === 0
                anchors.centerIn: parent
                text: root.expanded === "wifi" ? Translation.tr("No networks found") : Translation.tr("No devices found")
            }
        }
        Component {
            id: networks
            ListView {
                clip: true
                model: ScriptModel { values: Network.friendlyWifiNetworks }
                delegate: WifiNetworkItem {
                    required property WifiAccessPoint modelData
                    wifiNetwork: modelData
                    width: ListView.view.width
                }
            }
        }
        Component {
            id: devices
            ListView {
                clip: true
                model: ScriptModel { values: BluetoothStatus.friendlyDeviceList }
                delegate: BluetoothDeviceItem {
                    required property BluetoothDevice modelData
                    device: modelData
                    width: ListView.view.width
                }
            }
        }
    }
}
