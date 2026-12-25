pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking

Singleton {
    id: root

    readonly property var devices: Networking.devices ? Networking.devices.values : []

    function firstOfType(type) {
        for (var i = 0; i < devices.length; i++) {
            if (devices[i] && devices[i].type === type)
                return devices[i];
        }
        return null;
    }

    readonly property var wifiDevice: firstOfType(DeviceType.Wifi)
    readonly property var wiredDevice: firstOfType(DeviceType.Wired)

    readonly property bool hasWifi: root.wifiDevice !== null
    readonly property bool wifiConnected: wifiDevice !== null && wifiDevice.connected === true
    readonly property bool wiredConnected: wiredDevice !== null && wiredDevice.connected === true

    readonly property var activeWifi: {
        if (!wifiDevice || !wifiDevice.networks)
            return null;

        var nets = wifiDevice.networks.values;
        for (var i = 0; i < nets.length; i++) {
            if (nets[i] && nets[i].connected)
                return nets[i];
        }
        return null;
    }

    readonly property string kind: wiredConnected ? "ethernet" : (wifiConnected ? "wifi" : "")

    readonly property bool connected: kind !== ""
    readonly property bool wifiEnabled: Networking.wifiEnabled === true
    readonly property bool wifiHardwareEnabled: Networking.wifiHardwareEnabled === true

    readonly property string ssid: activeWifi ? (activeWifi.name || "") : ""
    readonly property int signal: activeWifi ? Math.round(Math.max(0, Math.min(1, activeWifi.signalStrength || 0)) * 100) : 0

    readonly property int linkSpeed: wiredDevice ? Math.round(wiredDevice.linkSpeed || 0) : 0

    readonly property string interfaceName: {
        if (root.wiredConnected && root.wiredDevice)
            return root.wiredDevice.name || "";
        if (root.wifiConnected && root.wifiDevice)
            return root.wifiDevice.name || "";
        return "";
    }

    readonly property string macAddress: {
        if (root.wiredConnected && root.wiredDevice)
            return root.wiredDevice.address || "";
        if (root.wifiConnected && root.wifiDevice)
            return root.wifiDevice.address || "";
        return "";
    }

    property string ipv4: ""
    property string ipv6: ""

    readonly property string addressScript: [
        'IFACE="${1:-}"',
        '[ -n "$IFACE" ] || exit 0',
        'command -v ip >/dev/null 2>&1 || exit 0',
        'ip -j addr show dev "$IFACE" scope global 2>/dev/null || echo "[]"'
    ].join("\n")

    function applyAddresses(text, iface) {
        if (iface !== root.interfaceName)
            return;

        var v4 = [];
        var v6 = [];
        var v6Deprecated = [];
        var parsed = [];
        try {
            parsed = JSON.parse(String(text || "[]"));
        } catch (e) {
            parsed = [];
        }
        if (!Array.isArray(parsed))
            parsed = [parsed];

        for (var i = 0; i < parsed.length; i++) {
            var dev = parsed[i];
            if (!dev || !Array.isArray(dev.addr_info))
                continue;
            for (var j = 0; j < dev.addr_info.length; j++) {
                var info = dev.addr_info[j];
                if (!info || !info.local)
                    continue;
                if (info.family === "inet") {
                    if (v4.indexOf(info.local) < 0)
                        v4.push(info.local);
                } else if (info.family === "inet6") {
                    if (info.deprecated) {
                        if (v6Deprecated.indexOf(info.local) < 0)
                            v6Deprecated.push(info.local);
                    } else if (v6.indexOf(info.local) < 0) {
                        v6.push(info.local);
                    }
                }
            }
        }

        root.ipv4 = v4.join(", ");
        root.ipv6 = (v6.length > 0 ? v6 : v6Deprecated).join(", ");
    }

    function refreshAddresses() {
        if (root.interfaceName.length === 0) {
            root.ipv4 = "";
            root.ipv6 = "";
            return;
        }
        if (addressProc.running)
            return;
        addressProc.command = ["bash", "-c", root.addressScript, "network-address", root.interfaceName];
        addressProc.running = true;
    }

    onInterfaceNameChanged: {
        root.ipv4 = "";
        root.ipv6 = "";
        if (root.interfaceName.length > 0)
            addressRefresh.restart();
    }

    readonly property var wifiIcons: ["signal_wifi_0_bar", "network_wifi_1_bar", "network_wifi_2_bar", "network_wifi_3_bar", "signal_wifi_4_bar"]

    readonly property string icon: {
        if (kind === "ethernet")
            return "lan";

        if (kind === "wifi") {
            if (signal <= 0)
                return "signal_wifi_off";
            return wifiIcons[Math.min(4, Math.floor(signal / 22))];
        }

        return "signal_wifi_off";
    }

    readonly property string tooltipText: {
        if (kind === "ethernet")
            return linkSpeed > 0 ? "Ethernet · " + linkSpeed + " Mbps" : "Ethernet · connected";

        if (kind === "wifi")
            return (ssid || "Wi-Fi") + " · " + signal + "%";

        if (!wifiHardwareEnabled)
            return "Wi-Fi unavailable";

        if (!wifiEnabled)
            return "Wi-Fi off";

        return "Offline";
    }

    property bool panelOpen: false
    property bool scanning: false

    Process {
        id: addressProc
        command: []
        running: false

        stdout: StdioCollector {
            id: addressOut
            waitForEnd: true
            onStreamFinished: root.applyAddresses(addressOut.text, addressProc.command[4] || "")
        }

        stderr: SplitParser {
            onRead: function (line) {}
        }

        onExited: function (exitCode, exitStatus) {
            if (root.interfaceName.length > 0 && addressProc.command[4] !== root.interfaceName)
                addressRefresh.restart();
        }
    }

    Timer {
        id: addressRefresh
        interval: 300
        repeat: false
        onTriggered: root.refreshAddresses()
    }

    Timer {
        id: addressPoll
        interval: 15000
        repeat: true
        running: root.panelOpen && root.connected && root.interfaceName.length > 0
        onTriggered: root.refreshAddresses()
    }

    Timer {
        id: scanTimer
        interval: 6000
        onTriggered: root.scanning = false
    }

    Connections {
        target: Networking
        function onWifiEnabledChanged() {
            if (root.panelOpen && root.wifiEnabled)
                root.startScan();
            else if (!root.wifiEnabled)
                root.stopScan();
        }
    }

    function setWifiEnabled(on) {
        if (!root.wifiHardwareEnabled)
            return;

        var target = on === true;
        if (Networking.wifiEnabled !== target)
            Networking.wifiEnabled = target;
    }

    function toggleWifi() {
        if (root.wifiHardwareEnabled)
            root.setWifiEnabled(!Networking.wifiEnabled);
    }

    function networkRank(n) {
        if (!n)
            return 9;
        if (n.connected)
            return 0;
        if (n.known)
            return 1;
        return 2;
    }

    readonly property var networks: {
        var out = [];
        if (!root.wifiDevice || !root.wifiDevice.networks)
            return out;

        var vals = root.wifiDevice.networks.values;
        for (var i = 0; i < vals.length; i++) {
            if (vals[i])
                out.push(vals[i]);
        }

        out.sort(function (a, b) {
            var ra = root.networkRank(a);
            var rb = root.networkRank(b);
            if (ra !== rb)
                return ra - rb;

            var sa = Number(a.signalStrength) || 0;
            var sb = Number(b.signalStrength) || 0;
            if (sb !== sa)
                return sb - sa;

            return String(a.name || "").localeCompare(String(b.name || ""));
        });

        return out;
    }

    function panelOpened(open) {
        root.panelOpen = open === true;
        if (root.panelOpen) {
            root.startScan();
            root.refreshAddresses();
        } else {
            root.stopScan();
        }
    }

    function startScan() {
        if (!root.wifiDevice || !root.wifiEnabled)
            return;

        root.wifiDevice.scannerEnabled = true;
        root.scanning = true;
        scanTimer.restart();
    }

    function scan() {
        if (!root.wifiDevice || !root.wifiEnabled)
            return;

        // Toggle so the backend issues RequestScan again.
        root.wifiDevice.scannerEnabled = false;
        Qt.callLater(function () {
            if (root.panelOpen && root.wifiEnabled && root.wifiDevice)
                root.wifiDevice.scannerEnabled = true;
        });

        root.scanning = true;
        scanTimer.restart();
    }

    function stopScan() {
        scanTimer.stop();
        root.scanning = false;
        if (root.wifiDevice)
            root.wifiDevice.scannerEnabled = false;
    }

    function signalPercent(n) {
        if (!n)
            return 0;
        return Math.round(Math.max(0, Math.min(1, Number(n.signalStrength) || 0)) * 100);
    }

    function signalBars(n) {
        if (!n)
            return 0;
        var s = Math.max(0, Math.min(1, Number(n.signalStrength) || 0));
        if (s <= 0)
            return 0;
        return Math.max(1, Math.min(4, Math.ceil(s * 4)));
    }

    function needsPassword(n) {
        if (!n)
            return false;
        var s = n.security;
        return s !== WifiSecurityType.Open && s !== WifiSecurityType.Owe;
    }

    function supportsPsk(n) {
        if (!n)
            return false;
        var s = n.security;
        return s === WifiSecurityType.WpaPsk || s === WifiSecurityType.Wpa2Psk || s === WifiSecurityType.Sae;
    }

    function securityLabel(n) {
        if (!n)
            return "Unknown";

        switch (n.security) {
        case WifiSecurityType.Open:
            return "Open";
        case WifiSecurityType.Owe:
            return "OWE";
        case WifiSecurityType.WpaPsk:
            return "WPA";
        case WifiSecurityType.Wpa2Psk:
            return "WPA2";
        case WifiSecurityType.Sae:
            return "WPA3";
        case WifiSecurityType.WpaEap:
            return "WPA-EAP";
        case WifiSecurityType.Wpa2Eap:
            return "WPA2-EAP";
        case WifiSecurityType.StaticWep:
        case WifiSecurityType.DynamicWep:
            return "WEP";
        case WifiSecurityType.Leap:
            return "LEAP";
        case WifiSecurityType.Wpa3SuiteB192:
            return "WPA3";
        default:
            return "Security";
        }
    }
}
