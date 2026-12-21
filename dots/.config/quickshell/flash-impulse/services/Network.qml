pragma Singleton
pragma ComponentBehavior: Bound

// Took many bits from https://github.com/caelestia-dots/shell (GPLv3)

import Quickshell
import Quickshell.Io
import QtQuick
import qs.services.network

/**
 * Network service with nmcli.
 */
Singleton {
    id: root

    property bool wifi: true
    property bool ethernet: false

    property bool wifiEnabled: false
    readonly property bool wifiScanning: rescanProcess.running
    property bool wifiConnecting: connectProc.running
    property WifiAccessPoint wifiConnectTarget
    property string pendingSsid: ""
    function pendingNetwork() {
        return root.wifiConnectTarget ?? root.wifiNetworks.find(ap => ap.ssid === root.pendingSsid)
    }
    readonly property list<WifiAccessPoint> wifiNetworks: []
    readonly property WifiAccessPoint active: wifiNetworks.find(n => n.active) ?? null
    readonly property list<var> friendlyWifiNetworks: [...wifiNetworks].sort((a, b) => {
        if (a.active && !b.active)
            return -1;
        if (!a.active && b.active)
            return 1;
        return b.strength - a.strength;
    })
    property string wifiStatus: "disconnected"

    property string networkName: ""
    readonly property int networkStrength: active?.strength ?? 0
    property string materialSymbol: root.ethernet
        ? "lan"
        : (root.wifiEnabled && root.wifiStatus === "connected")
            ? (
                (root.active?.strength ?? 0) > 83 ? "signal_wifi_4_bar" :
                (root.active?.strength ?? 0) > 67 ? "network_wifi" :
                (root.active?.strength ?? 0) > 50 ? "network_wifi_3_bar" :
                (root.active?.strength ?? 0) > 33 ? "network_wifi_2_bar" :
                (root.active?.strength ?? 0) > 17 ? "network_wifi_1_bar" :
                "signal_wifi_0_bar"
            )
            : (root.wifiStatus === "connecting")
                ? "signal_wifi_statusbar_not_connected"
                : (root.wifiStatus === "disconnected")
                    ? "wifi_find"
                    : (root.wifiStatus === "disabled")
                        ? "signal_wifi_off"
                        : "signal_wifi_bad"

    // Control
    function enableWifi(enabled = true): void {
        const cmd = enabled ? "on" : "off";
        enableWifiProc.exec(["nmcli", "radio", "wifi", cmd]);
    }

    function toggleWifi(): void {
        enableWifi(!wifiEnabled);
    }

    function rescanWifi(): void {
        if (!rescanProcess.running) rescanProcess.running = true
    }

    function connectToWifiNetwork(accessPoint: WifiAccessPoint): void {
        if (!accessPoint || connectProc.running || changePasswordProc.running) return;
        root.pendingSsid = accessPoint.ssid;
        accessPoint.askingPassword = false;
        root.wifiConnectTarget = accessPoint;
        // We use this instead of `nmcli connection up SSID` because this also creates a connection profile
        connectProc.exec(["nmcli", "dev", "wifi", "connect", accessPoint.ssid])

    }

    function disconnectWifiNetwork(): void {
        if (active) disconnectProc.exec(["nmcli", "connection", "down", active.ssid]);
    }

    function openPublicWifiPortal() {
        Quickshell.execDetached(["xdg-open", "https://nmcheck.gnome.org/"]) // From some StackExchange thread, seems to work
    }

    function changePassword(network: WifiAccessPoint, password: string, username = ""): void {
        // TODO: enterprise wifi with username
        if (!network || connectProc.running || changePasswordProc.running) return;
        root.pendingSsid = network.ssid;
        root.wifiConnectTarget = network;
        network.askingPassword = false;
        changePasswordProc.exec({
            "environment": {
                "PASSWORD": password,
                "SSID": network.ssid
            },
            "command": ["bash", "-c", 'nmcli connection modify "$SSID" wifi-sec.psk "$PASSWORD"']
        })
    }

    Process {
        id: enableWifiProc
    }

    Process {
        id: connectProc
        environment: ({
            LANG: "C",
            LC_ALL: "C"
        })
        stdout: SplitParser {
            onRead: line => {
                // print(line)
                getNetworks.running = true
            }
        }
        stderr: SplitParser {
            onRead: line => {
                // print("err:", line)
                if (line.includes("Secrets were required")) {
                    const ap = root.pendingNetwork();
                    if (ap) ap.askingPassword = true;
                }
            }
        }
        onExited: (exitCode, exitStatus) => {
            const ap = root.pendingNetwork();
            if (ap) ap.askingPassword = (exitCode !== 0);
            root.pendingSsid = "";
            root.wifiConnectTarget = null
        }
    }

    Process {
        id: disconnectProc
        stdout: SplitParser {
            onRead: getNetworks.running = true
        }
    }

    Process {
        id: changePasswordProc
        onExited: code => {
            const ap = root.pendingNetwork();
            if (code === 0 && ap) {
                connectProc.exec(["nmcli", "dev", "wifi", "connect", ap.ssid]);
            } else {
                if (ap) ap.askingPassword = true;
                root.pendingSsid = "";
                root.wifiConnectTarget = null;
            }
        }
    }

    Process {
        id: rescanProcess
        command: ["nmcli", "dev", "wifi", "list", "--rescan", "yes"]
        // A scan can return no rows, including while the radio wakes up.
        // Refresh the cached list once, including empty and error exits.
        onExited: getNetworks.running = true
    }

    function update() {
        updateConnectionType.running = true
        wifiStatusProcess.running = true
        updateNetworkName.running = true
        if (!rescanProcess.running) getNetworks.running = true
    }

    Timer {
        id: refresh
        interval: 120
        onTriggered: root.update()
    }
    Process {
        running: true
        // An abruptly terminated shell cannot reap its monitor. On Linux
        // let the kernel stop the listener when the parent disappears.
        command: ["sh", "-c", "if command -v setpriv >/dev/null 2>&1; then exec setpriv --pdeathsig TERM -- nmcli monitor; fi; exec nmcli monitor"]
        stdout: SplitParser {
            // A single reconnect emits a burst of device and route updates.
            onRead: if (!refresh.running) refresh.start()
        }
    }

    Process {
        id: updateConnectionType
        command: ["sh", "-c", "nmcli -t -f TYPE,STATE d status && nmcli -t -f CONNECTIVITY g"]
        environment: ({ LC_ALL: "C" })
        running: true
        stdout: StdioCollector { id: statusOutput }
        onExited: code => {
            if (code !== 0) return
            const lines = statusOutput.text.trim().split('\n');
            const connectivity = lines.pop() // none, limited, full
            let hasEthernet = false;
            let hasWifi = false;
            let wifiStatus = "disconnected";
            lines.forEach(line => {
                if (line.startsWith("ethernet:connected"))
                    hasEthernet = true;
                else if (line.includes("wifi:")) {
                    if (line.includes("disconnected")) {
                        wifiStatus = "disconnected"
                    }
                    else if (line.includes("connected")) {
                        hasWifi = true;
                        wifiStatus = "connected"

                        if (connectivity === "limited") {
                            hasWifi = false;
                            wifiStatus = "limited"
                        }
                    }
                    else if (line.includes("connecting")) {
                        wifiStatus = "connecting"
                    }
                    else if (line.includes("unavailable")) {
                        wifiStatus = "disabled"
                    }
                }
            });
            root.wifiStatus = wifiStatus;
            root.ethernet = hasEthernet;
            root.wifi = hasWifi;
        }
    }

    Process {
        id: updateNetworkName
        command: ["nmcli", "-g", "NAME", "--escape", "no", "c", "show", "--active"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.networkName = text.split("\n")[0]
        }
    }

    Process {
        id: wifiStatusProcess
        command: ["nmcli", "radio", "wifi"]
        Component.onCompleted: running = true
        environment: ({
            LANG: "C",
            LC_ALL: "C"
        })
        stdout: StdioCollector {
            onStreamFinished: {
                root.wifiEnabled = text.trim() === "enabled";
            }
        }
    }

    Process {
        id: getNetworks
        running: true
        command: ["nmcli", "-g", "ACTIVE,SIGNAL,FREQ,SSID,BSSID,SECURITY", "d", "w", "list", "--rescan", "no"]
        environment: ({
            LANG: "C",
            LC_ALL: "C"
        })
        stdout: StdioCollector {
            onStreamFinished: {
                // nmcli escapes both the separator and backslashes in SSIDs.
                const allNetworks = text.split("\n").map(line => {
                    const fields = [""]
                    for (let i = 0; i < line.length; ++i) {
                        if (line[i] === ":") fields.push("")
                        else {
                            if (line[i] === "\\" && i + 1 < line.length) ++i
                            fields[fields.length - 1] += line[i]
                        }
                    }
                    return {
                        active: fields[0] === "yes",
                        strength: parseInt(fields[1]) || 0,
                        frequency: parseInt(fields[2]) || 0,
                        ssid: fields[3],
                        bssid: fields[4] ?? "",
                        security: fields[5] ?? ""
                    }
                }).filter(n => n.ssid)

                // Group networks by SSID and prioritize connected ones
                const networkMap = new Map();
                for (const network of allNetworks) {
                    const existing = networkMap.get(network.ssid);
                    if (!existing) {
                        networkMap.set(network.ssid, network);
                    } else {
                        // Prioritize active/connected networks
                        if (network.active && !existing.active) {
                            networkMap.set(network.ssid, network);
                        } else if (!network.active && !existing.active) {
                            // If both are inactive, keep the one with better signal
                            if (network.strength > existing.strength) {
                                networkMap.set(network.ssid, network);
                            }
                        }
                        // If existing is active and new is not, keep existing
                    }
                }

                const wifiNetworks = Array.from(networkMap.values());

                const rNetworks = root.wifiNetworks;

                const destroyed = rNetworks.filter(rn => !wifiNetworks.find(n => n.frequency === rn.frequency && n.ssid === rn.ssid && n.bssid === rn.bssid));
                for (const network of destroyed)
                    rNetworks.splice(rNetworks.indexOf(network), 1).forEach(n => n.destroy());

                for (const network of wifiNetworks) {
                    const match = rNetworks.find(n => n.frequency === network.frequency && n.ssid === network.ssid && n.bssid === network.bssid);
                    if (match) {
                        match.lastIpcObject = network;
                    } else {
                        rNetworks.push(apComp.createObject(root, {
                            lastIpcObject: network
                        }));
                    }
                }
            }
        }
    }

    Component {
        id: apComp

        WifiAccessPoint {}
    }
}
