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
        readonly property color ink: !model.toggled ? Impulse.ink
            : wifi ? (root.compact ? Impulse.warmInk : Impulse.accent)
            : root.compact ? Impulse.coolInk : Impulse.blue
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: root.compact ? 78 : 68
        radius: root.compact ? 24 : 19
        color: !model.toggled ? Impulse.surface
            : wifi ? (root.compact ? Impulse.warm : Impulse.warmTint)
            : root.compact ? Impulse.cool : Impulse.coolTint
        Behavior on color { ColorAnimation { duration: Impulse.ms(200) } }
        Behavior on radius { ImpulseMove {} }
        enabled: model.available
        opacity: enabled ? 1 : 0.55

        RowLayout {
            anchors.fill: parent
            anchors.rightMargin: 8
            spacing: 0
            RippleButton {
                id: toggle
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
                    anchors.leftMargin: root.compact ? 15 : 13
                    anchors.rightMargin: 4
                    spacing: 10
                    MaterialSymbol {
                        id: glyph
                        text: tile.model.icon
                        color: tile.ink
                        iconSize: root.compact ? 25 : 21
                        Behavior on color { ColorAnimation { duration: Impulse.ms(170) } }
                        transform: ImpulsePop { id: pop; item: glyph; hovered: toggle.hovered; strength: 0.22 }
                        onTextChanged: pop.play()
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        ImpulseText {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: tile.wifi && !Network.ethernet ? "Wi-Fi" : tile.model.name
                            font.pixelSize: root.compact ? 16 : 15
                            weight: 700
                            color: tile.ink
                        }
                        ImpulseText {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            roll: true
                            textFormat: Text.PlainText
                            text: !tile.model.available ? Translation.tr("Unavailable")
                                : tile.wifi && Network.ethernet ? "Ethernet"
                                : tile.model.toggled ? tile.model.statusText || Translation.tr("On") : Translation.tr("Off")
                            font.pixelSize: 13
                            opacity: 0.82
                            color: tile.ink
                        }
                    }
                }
            }
            PanelAction {
                implicitWidth: root.compact ? 32 : 28
                implicitHeight: implicitWidth
                ink: tile.ink
                colBackground: Qt.alpha("#ffffff", 0.18)
                colBackgroundHover: Qt.alpha("#ffffff", 0.28)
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
        spacing: 10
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
            Behavior on implicitHeight { enabled: drawer.progress === 1; ImpulseMove {} }
            color: Impulse.surface
            radius: 20
            Loader {
                id: list
                anchors.fill: parent
                anchors.margins: 8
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
                    buttonRadius: 15
                    horizontalPadding: 12
                }
            }
        }
        Component {
            id: devices
            ListView {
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
                    buttonRadius: 15
                    horizontalPadding: 12
                }
            }
        }
    }
}
