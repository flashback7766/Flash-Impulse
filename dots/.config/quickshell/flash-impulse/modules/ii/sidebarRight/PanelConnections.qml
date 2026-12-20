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
    property real entrance: 1
    property string lastKind: "wifi"
    spacing: 0
    onEntranceChanged: if (entrance === 0) expanded = ""

    function stopDiscovery() {
        if (scanningAdapter) scanningAdapter.discovering = false
        scanningAdapter = null
    }
    function reveal(kind) {
        expanded = expanded === kind ? "" : kind
        if (expanded === "wifi") {
            if (!Network.wifiEnabled) Network.enableWifi()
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
    onExpandedChanged: {
        if (expanded !== "") lastKind = expanded
        if (expanded !== "bt") stopDiscovery()
    }
    Component.onDestruction: stopDiscovery()
    Connections {
        target: GlobalStates
        function onSidebarRightOpenChanged() {
            if (!GlobalStates.sidebarRightOpen) root.stopDiscovery()
        }
    }

    component Tile: Rectangle {
        id: tile
        required property QuickToggleModel model
        required property string kind
        readonly property bool wifi: kind === "wifi"
        readonly property color ink: model.toggled ? Impulse.accent : Impulse.muted
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: 62
        radius: Impulse.cardRadius
        color: root.expanded === kind ? Qt.tint(Impulse.surface, Qt.alpha(Impulse.accent, 0.055)) : Impulse.surface
        Behavior on color { ColorAnimation { duration: Impulse.ms(190) } }
        border.width: 1
        border.color: root.expanded === kind ? Qt.alpha(Impulse.accent, 0.55) : Impulse.line
        Behavior on border.color { ColorAnimation { duration: Impulse.ms(170) } }
        enabled: model.available
        opacity: enabled ? 1 : 0.55

        RowLayout {
            anchors.fill: parent
            anchors.rightMargin: 8
            spacing: 0
            ImpulseButton {
                id: toggle
                Layout.fillHeight: true
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                buttonRadius: tile.radius
                colBackgroundHover: Impulse.field
                Accessible.name: tile.model.name
                onClicked: {
                    if (tile.kind === root.expanded) root.expanded = ""
                    tile.model.mainAction()
                }
                holdForMenu: true
                altAction: () => root.reveal(tile.kind)
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 4
                    spacing: Impulse.gap
                    MaterialSymbol {
                        text: tile.model.icon
                        scale: toggle.down ? 0.9 : 1
                        Behavior on scale { ImpulseMove { time: toggle.down ? 80 : 220 } }
                        color: tile.ink
                        iconSize: 21
                        Behavior on color { ColorAnimation { duration: Impulse.ms(170) } }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Impulse.textGap
                        ImpulseText {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: tile.wifi && !Network.ethernet ? "Wi-Fi" : tile.model.name
                            font.pixelSize: 15
                            weight: 630
                            color: Impulse.ink
                        }
                        ImpulseText {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                            text: !tile.model.available ? Translation.tr("Unavailable")
                                : tile.wifi && Network.ethernet ? "Ethernet"
                                : tile.model.toggled ? tile.model.statusText || Translation.tr("On") : Translation.tr("Off")
                            font.pixelSize: 13
                            color: Impulse.muted
                        }
                    }
                }
            }
            PanelAction {
                implicitWidth: root.compact ? 32 : 28
                implicitHeight: implicitWidth
                ink: Impulse.muted
                colBackgroundHover: Impulse.field
                symbolSize: 18
                symbol: "expand_more"
                symbolRotation: root.expanded === tile.kind ? 180 : 0
                hint: tile.wifi ? Translation.tr("Connect to Wi-Fi") : Translation.tr("Bluetooth devices")
                onClicked: root.reveal(tile.kind)
            }
        }
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: Impulse.gap
        Tile { kind: "wifi"; model: NetworkToggle {} }
        Tile { kind: "bt"; model: BluetoothToggle {} }
    }
    ImpulseReveal {
        id: drawer
        shown: root.expanded !== ""
        gap: 8
        Rectangle {
            width: parent.width
            implicitHeight: Math.min(233, Math.max(50, list.item?.contentHeight ?? 0)) + 16
            Behavior on implicitHeight { enabled: drawer.shown && drawer.progress === 1; ImpulseMove {} }
            color: Impulse.surface
            radius: Impulse.cardRadius
            // Move the edge accent with the chosen network list.
            Rectangle {
                property real center: parent.width * (root.lastKind === "wifi" ? 0.25 : 0.75)
                Behavior on center { enabled: drawer.progress === 1; ImpulseMove { time: 290 } }
                x: center - width / 2
                width: 48 * drawer.progress
                height: 2
                radius: 1
                color: Impulse.accent
            }
            Loader {
                id: list
                anchors.fill: parent
                anchors.margins: Impulse.gap
                active: drawer.shown || drawer.progress > 0
                sourceComponent: root.lastKind === "wifi" ? networks : devices
                onLoaded: if (drawer.progress > 0) changeList.restart()
                transform: Translate { id: shift }
                ParallelAnimation {
                    id: changeList
                    ImpulseMove { target: shift; property: "x"; from: root.lastKind === "wifi" ? -16 : 16; to: 0 }
                    ImpulseMove { target: list; property: "opacity"; from: 0; to: 1 }
                }
                ImpulseText {
                    visible: parent.item?.count === 0
                    anchors.centerIn: parent
                    text: root.lastKind === "wifi" ? Translation.tr("No networks found") : Translation.tr("No devices found")
                }
            }
        }
        Component {
            id: networks
            ListView {
                id: connectionList
                ScrollEdgeFade { target: connectionList; color: Impulse.surface }
                add: Transition { ImpulseMove { property: "opacity"; from: 0; to: 1 } }
                displaced: Transition { ImpulseMove { property: "y" } }
                clip: true
                model: ScriptModel { values: Network.friendlyWifiNetworks }
                delegate: WifiNetworkItem {
                    required property WifiAccessPoint modelData
                    wifiNetwork: modelData
                    inlineList: true
                    colBackgroundHover: Impulse.field
                    width: ListView.view.width
                    buttonRadius: Impulse.controlRadius
                    horizontalPadding: Impulse.cardInset
                }
            }
        }
        Component {
            id: devices
            ListView {
                id: connectionList
                ScrollEdgeFade { target: connectionList; color: Impulse.surface }
                add: Transition { ImpulseMove { property: "opacity"; from: 0; to: 1 } }
                displaced: Transition { ImpulseMove { property: "y" } }
                clip: true
                model: ScriptModel { values: BluetoothStatus.friendlyDeviceList }
                delegate: BluetoothDeviceItem {
                    required property BluetoothDevice modelData
                    device: modelData
                    inlineList: true
                    colBackgroundHover: Impulse.field
                    width: ListView.view.width
                    buttonRadius: Impulse.controlRadius
                    horizontalPadding: Impulse.cardInset
                }
            }
        }
    }
}
