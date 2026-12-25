pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io

Singleton {
    id: root

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool available: root.adapter !== null
    readonly property bool enabled: root.adapter ? root.adapter.enabled === true : false
    readonly property bool blocked: root.adapter ? root.adapter.state === BluetoothAdapterState.Blocked : false
    readonly property bool discovering: root.adapter ? root.adapter.discovering === true : false

    readonly property bool agentDesired: root.available && root.enabled
    readonly property bool agentActive: agentProc.running && root.agentReady
    property bool agentReady: false
    property bool agentConfigured: false
    property string agentBuffer: ""
    property int agentRestarts: 0

    property string pairTargetAddress: ""
    property bool pairPromptActive: false
    property string pairPromptKind: ""
    property string pairPromptPasskey: ""
    property string pairPromptService: ""

    readonly property string pairPromptDeviceAddress: {
        if (root.pairTargetAddress !== "")
            return root.pairTargetAddress;
        for (var i = 0; i < root.allDevices.length; i++) {
            var x = root.allDevices[i];
            if (x && x.pairing)
                return String(x.address || "");
        }
        return "";
    }

    readonly property string pairPromptDeviceName: {
        var d = root.deviceByAddress(root.pairTargetAddress);
        if (d)
            return root.label(d);
        for (var i = 0; i < root.allDevices.length; i++) {
            var x = root.allDevices[i];
            if (x && x.pairing)
                return root.label(x);
        }
        return root.pairTargetAddress !== "" ? root.pairTargetAddress : "Bluetooth device";
    }

    readonly property var allDevices: Bluetooth.devices ? Bluetooth.devices.values : []

    readonly property var devices: {
        var out = [];
        var src = root.allDevices;
        for (var i = 0; i < src.length; i++) {
            var d = src[i];
            if (!d)
                continue;
            var known = d.connected || d.paired || d.bonded;
            var named = (d.name && d.name.length > 0) || (d.deviceName && d.deviceName.length > 0);
            if (known || named)
                out.push(d);
        }

        out.sort(function (a, b) {
            var ra = a.connected ? 0 : (a.paired || a.bonded) ? 1 : 2;
            var rb = b.connected ? 0 : (b.paired || b.bonded) ? 1 : 2;
            if (ra !== rb)
                return ra - rb;
            return root.label(a).localeCompare(root.label(b));
        });
        return out;
    }

    readonly property var connectedDevices: {
        var out = [];
        if (!root.enabled)
            return out;
        for (var i = 0; i < root.allDevices.length; i++) {
            var d = root.allDevices[i];
            if (d && d.connected)
                out.push(d);
        }
        return out;
    }

    readonly property int connectedCount: root.connectedDevices.length
    readonly property bool connected: root.connectedCount > 0

    readonly property string icon: !root.enabled ? "bluetooth_disabled" : (root.connected ? "bluetooth_connected" : "bluetooth")

    readonly property string tooltipText: {
        if (!root.available)
            return "Bluetooth unavailable";
        if (root.blocked)
            return "Bluetooth blocked";
        if (root.connected)
            return "Bluetooth · " + root.connectedCount + " connected";
        return root.enabled ? "Bluetooth on" : "Bluetooth off";
    }

    function label(device) {
        if (!device)
            return "";
        return device.name || device.deviceName || device.address || "Device";
    }

    function batteryPercent(device) {
        if (!device || !device.batteryAvailable)
            return -1;
        var b = Number(device.battery);
        if (!isFinite(b) || b < 0 || b > 1)
            return -1;
        return Math.round(b * 100);
    }

    function batteryText(device) {
        var pct = root.batteryPercent(device);
        return pct >= 0 ? pct + "%" : "";
    }

    function isPaired(device) {
        return device ? (device.paired === true || device.bonded === true) : false;
    }

    function deviceIcon(device) {
        if (!device)
            return "bluetooth";
        var ic = String(device.icon || "").toLowerCase();
        if (ic === "audio-headphones")
            return "headphones";
        if (ic === "audio-headset")
            return "headset";
        if (ic === "audio-card" || ic === "audio-speakers")
            return "speaker";
        if (ic === "input-mouse")
            return "mouse";
        if (ic === "input-keyboard")
            return "keyboard";
        if (ic === "input-gaming")
            return "sports_esports";
        if (ic === "phone" || ic === "smartphone")
            return "smartphone";
        if (ic === "computer")
            return "computer";
        return "bluetooth";
    }

    function typeLabel(device) {
        if (!device)
            return "Device";
        var ic = String(device.icon || "").toLowerCase();
        if (ic === "audio-headphones")
            return "Headphones";
        if (ic === "audio-headset")
            return "Headset";
        if (ic === "audio-card" || ic === "audio-speakers")
            return "Speaker";
        if (ic === "input-mouse")
            return "Mouse";
        if (ic === "input-keyboard")
            return "Keyboard";
        if (ic === "input-gaming")
            return "Controller";
        if (ic === "phone" || ic === "smartphone")
            return "Phone";
        if (ic === "computer")
            return "Computer";
        return ic.length > 0 ? ic.replace(/[-_]/g, " ") : "Device";
    }

    function setEnabled(on) {
        if (root.adapter)
            root.adapter.enabled = on === true;
    }

    function toggle() {
        if (root.adapter)
            root.adapter.enabled = !root.adapter.enabled;
    }

    function setDiscovering(on) {
        if (!root.adapter || !root.adapter.enabled)
            return;
        root.adapter.discovering = on === true;
    }

    function toggleScan() {
        if (!root.adapter || !root.adapter.enabled)
            return;
        root.adapter.discovering = !root.adapter.discovering;
    }

    // ── BlueZ pairing agent ─────────────────────────────────────────────
    function deviceByAddress(addr) {
        if (!addr)
            return null;
        for (var i = 0; i < root.allDevices.length; i++) {
            var d = root.allDevices[i];
            if (d && String(d.address || "") === String(addr))
                return d;
        }
        return null;
    }

    function writeAgent(line) {
        if (agentProc.running)
            agentProc.write(line + "\n");
    }

    function ensureAgent() {
        if (root.agentDesired && !agentProc.running && !agentRestart.running)
            root.startAgent();
    }

    function startAgent() {
        if (!root.agentDesired || agentProc.running)
            return;
        root.agentReady = false;
        root.agentConfigured = false;
        root.agentBuffer = "";
        root.clearPairPrompt();
        agentProc.running = true;
    }

    function stopAgent() {
        agentRestart.stop();
        if (agentProc.running)
            agentProc.running = false;
        root.agentReady = false;
        root.agentConfigured = false;
        root.agentBuffer = "";
        root.clearPairPrompt();
    }

    function clearPairPrompt() {
        displayPromptTimeout.stop();
        root.pairPromptActive = false;
        root.pairPromptKind = "";
        root.pairPromptPasskey = "";
        root.pairPromptService = "";
        root.agentBuffer = "";
    }

    function showPairPrompt(kind, passkey, service) {
        root.pairPromptKind = kind;
        root.pairPromptPasskey = passkey || "";
        root.pairPromptService = service || "";
        root.pairPromptActive = true;
        root.agentBuffer = "";
        if (kind === "display" || kind === "displayPin")
            displayPromptTimeout.restart();
        else
            displayPromptTimeout.stop();
    }

    function cancelPairTarget() {
        var target = root.deviceByAddress(root.pairTargetAddress);
        var cancelled = false;
        if (target && target.pairing) {
            target.cancelPair();
            cancelled = true;
        }
        if (!cancelled) {
            for (var i = 0; i < root.allDevices.length; i++) {
                var d = root.allDevices[i];
                if (d && d.pairing) {
                    d.cancelPair();
                    cancelled = true;
                }
            }
        }
    }

    function answerPairPrompt(accept, input) {
        if (!root.pairPromptActive)
            return false;

        var kind = root.pairPromptKind;
        if (kind === "confirm" || kind === "auth") {
            root.writeAgent(accept ? "yes" : "no");
        } else if (kind === "passkey") {
            var passkey = String(input || "").replace(/[^0-9]/g, "");
            if (!accept)
                return false;
            if (passkey.length === 0 || passkey.length > 6)
                return false;
            root.writeAgent(passkey);
        } else if (kind === "pin") {
            var pin = String(input || "").trim();
            if (!accept)
                return false;
            if (pin.length === 0 || pin.length > 16)
                return false;
            root.writeAgent(pin);
        } else if (kind === "display" || kind === "displayPin") {
            if (!accept)
                root.cancelPairTarget();
        } else {
            return false;
        }

        root.clearPairPrompt();
        return true;
    }

    function rejectPairPrompt() {
        if (!root.pairPromptActive)
            return;

        var kind = root.pairPromptKind;
        if (kind === "confirm" || kind === "auth") {
            root.writeAgent("no");
        } else {
            root.cancelPairTarget();
        }
        root.clearPairPrompt();
    }

    function handleAgentChunk(data) {
        var clean = String(data).replace(/\u001b\[[0-9;?]*[A-Za-z]/g, "").replace(/[\r\u0008\u0001\u0002]/g, "");
        if (clean.length === 0)
            return;

        root.agentBuffer += clean;
        if (root.agentBuffer.length > 16384)
            root.agentBuffer = root.agentBuffer.slice(-8192);

        if (!root.agentConfigured) {
            if (root.agentBuffer.indexOf("Agent registered") >= 0) {
                root.agentConfigured = true;
                root.agentReady = false;
                root.agentBuffer = "";
                // --agent only registers the agent; make it the default so
                // bluetoothd routes pairing requests to this process.
                root.writeAgent("default-agent");
            } else if (/Failed to register agent/i.test(root.agentBuffer)) {
                // The old process may still own the agent path for a moment.
                root.agentBuffer = "";
                root.restartAgentProcess();
            }
            return;
        }

        if (!root.agentReady) {
            if (root.agentBuffer.indexOf("Default agent request successful") >= 0) {
                root.agentReady = true;
                root.agentRestarts = 0;
                root.agentBuffer = "";
            } else if (/Failed to request default agent/i.test(root.agentBuffer)) {
                root.agentBuffer = "";
                root.restartAgentProcess();
            }
            return;
        }

        root.parseAgentPrompt();
    }

    function restartAgentProcess() {
        root.agentReady = false;
        root.agentConfigured = false;
        root.agentBuffer = "";
        root.clearPairPrompt();
        if (agentProc.running)
            agentProc.running = false;
        else
            root.scheduleAgentRestart();
    }

    function scheduleAgentRestart() {
        var delay = Math.min(1000 * Math.pow(2, Math.min(root.agentRestarts, 4)), 15000);
        root.agentRestarts += 1;
        agentRestart.interval = delay;
        agentRestart.restart();
    }

    function parseAgentPrompt() {
        var displayOnly = root.pairPromptKind === "display" || root.pairPromptKind === "displayPin";
        if (root.pairPromptActive && !displayOnly) {
            if (root.agentBuffer.length > 4096)
                root.agentBuffer = root.agentBuffer.slice(-2048);
            return;
        }

        var buf = root.agentBuffer;
        if (!/passkey|PIN|Authorize|Accept pairing|\[agent\]/i.test(buf)) {
            if (buf.length > 4096)
                root.agentBuffer = buf.slice(-2048);
            return;
        }

        var m = buf.match(/Confirm passkey\s+(\d+)\s+\(yes\/no\):\s*/i);
        if (m) {
            root.showPairPrompt("confirm", m[1], "");
            return;
        }
        if (/Enter passkey\s+\(number in 0-999999\):\s*/i.test(buf)) {
            root.showPairPrompt("passkey", "", "");
            return;
        }
        if (/Enter PIN code:\s*/i.test(buf)) {
            root.showPairPrompt("pin", "", "");
            return;
        }
        m = buf.match(/Authorize service\s+(.+?)\s+\(yes\/no\):\s*/i);
        if (m) {
            root.showPairPrompt("auth", "", m[1].trim());
            return;
        }
        if (/Accept pairing\s+\(yes\/no\):\s*/i.test(buf)) {
            root.showPairPrompt("auth", "", "");
            return;
        }
        m = buf.match(/(?:\[agent\]\s*)?PIN code:\s*(\d{1,16})/i);
        if (m) {
            root.showPairPrompt("displayPin", m[1], "");
            return;
        }
        m = buf.match(/Passkey:\s*(\d{1,6})/i);
        if (m) {
            root.showPairPrompt("display", m[1], "");
            return;
        }

        if (buf.length > 4096)
            root.agentBuffer = buf.slice(-2048);
    }

    onAgentDesiredChanged: {
        if (root.agentDesired) {
            root.agentRestarts = 0;
            root.startAgent();
        } else {
            root.stopAgent();
        }
    }

    Component.onCompleted: {
        if (root.agentDesired)
            root.startAgent();
    }

    Process {
        id: agentProc

        command: ["bluetoothctl", "--agent", "KeyboardDisplay"]
        stdinEnabled: true

        stdout: SplitParser {
            splitMarker: ""
            onRead: data => root.handleAgentChunk(data)
        }

        stderr: SplitParser {
            splitMarker: ""
            onRead: data => root.handleAgentChunk(data)
        }

        onExited: {
            root.agentReady = false;
            root.agentConfigured = false;
            root.agentBuffer = "";
            root.clearPairPrompt();
            if (root.agentDesired)
                root.scheduleAgentRestart();
        }
    }

    Timer {
        id: agentRestart
        interval: 1000
        repeat: false
        onTriggered: root.startAgent()
    }

    Timer {
        id: displayPromptTimeout
        interval: 60000
        repeat: false
        onTriggered: {
            if (root.pairPromptKind === "display" || root.pairPromptKind === "displayPin")
                root.clearPairPrompt();
        }
    }
}
