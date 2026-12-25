import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Bluetooth as QBluetooth
import qs.services
import qs.components
import qs.theme

PanelWindow {
    id: win

    property var barWindow: null
    property real anchorX: 0
    property bool open: false
    property bool centered: false

    property string expandedAddress: ""
    property string confirmForgetAddress: ""
    property string pendingPairAddress: ""
    property string pendingLinkAddress: ""
    property bool pendingLinkPair: false
    property string postPairAddress: ""
    property int postPairRetries: 0
    property int postPairBusyWaits: 0
    property bool postPairLinkUp: false
    property string actionError: ""

    property string focusSection: "list"
    property int selectedIndex: -1
    property int drawerButton: 0

    readonly property real barOffsetX: win.barWindow ? (win.width - win.barWindow.width) / 2 : 0
    readonly property real barOffsetY: win.barWindow ? win.barWindow.margins.top : 12
    readonly property real barBottom: win.barOffsetY + (win.barWindow ? win.barWindow.height : 36)
    readonly property int panelWidth: 340
    readonly property int listCap: Math.max(140, Math.min(260, win.height - 360))
    readonly property var devices: Bluetooth.devices
    readonly property bool usable: Bluetooth.available && Bluetooth.enabled && !Bluetooth.blocked

    property bool closing: false
    property real closeHeight: 0
    property real closeListHeight: 0
    property real reveal: win.open ? 1 : 0

    function findDevice(addr) {
        for (var i = 0; i < win.devices.length; i++) {
            var d = win.devices[i];
            if (d && String(d.address || "") === addr)
                return d;
        }
        return null;
    }

    function startScan() {
        if (!Bluetooth.enabled)
            return;
        Bluetooth.setDiscovering(true);
        scanTimer.restart();
    }

    function stopScan() {
        scanTimer.stop();
        if (Bluetooth.available && Bluetooth.enabled)
            Bluetooth.setDiscovering(false);
    }

    function toggleScan() {
        if (!Bluetooth.enabled)
            return;
        if (Bluetooth.discovering)
            win.stopScan();
        else
            win.startScan();
    }

    function deviceBusy(device) {
        if (!device)
            return false;
        return device.state === QBluetooth.BluetoothDeviceState.Connecting || device.state === QBluetooth.BluetoothDeviceState.Disconnecting;
    }

    function deviceStateText(device) {
        if (!device)
            return "";
        var addr = String(device.address || "");
        if (device.pairing || (addr !== "" && win.pendingPairAddress === addr))
            return "Pairing…";
        if (device.state === QBluetooth.BluetoothDeviceState.Connecting)
            return "Connecting…";
        if (device.state === QBluetooth.BluetoothDeviceState.Disconnecting)
            return "Disconnecting…";
        if (device.connected)
            return "Connected";
        if (Bluetooth.isPaired(device))
            return "Paired";
        return "Available";
    }

    function actionLabel(device) {
        if (!device)
            return "Connect";
        var addr = String(device.address || "");
        if (device.pairing || (addr !== "" && win.pendingPairAddress === addr))
            return "Cancel pairing";
        if (device.state === QBluetooth.BluetoothDeviceState.Connecting)
            return "Connecting…";
        if (device.state === QBluetooth.BluetoothDeviceState.Disconnecting)
            return "Disconnecting…";
        if (device.connected)
            return "Disconnect";
        if (Bluetooth.isPaired(device))
            return "Connect";
        return "Pair & connect";
    }

    function pairInProgress() {
        if (Bluetooth.pairPromptActive || (win.pendingLinkPair && win.pendingLinkAddress !== ""))
            return true;
        if (win.pendingPairAddress === "")
            return false;
        var dev = win.findDevice(win.pendingPairAddress);
        return dev ? dev.pairing === true : false;
    }

    function clearPendingPair() {
        win.pendingPairAddress = "";
        win.pendingLinkAddress = "";
        linkStart.stop();
        pairTimeout.stop();
        pairCheck.stop();
    }

    function clearPostPair() {
        win.postPairAddress = "";
        win.postPairRetries = 0;
        win.postPairBusyWaits = 0;
        win.postPairLinkUp = false;
        postPairConnectTimer.stop();
        postPairStableTimer.stop();
    }

    function beginLink(device, pair) {
        if (!device)
            return;
        var addr = String(device.address || "");
        if (addr === "")
            return;

        win.actionError = "";
        win.pendingLinkAddress = addr;
        win.pendingLinkPair = pair;
        win.pendingPairAddress = pair ? addr : "";
        Bluetooth.pairTargetAddress = pair ? addr : "";

        // BlueZ can drop or stall a fresh link while discovery is still running.
        if (Bluetooth.discovering)
            win.stopScan();
        linkStart.restart();
    }

    function runLink() {
        var addr = win.pendingLinkAddress;
        if (addr === "")
            return;
        win.pendingLinkAddress = "";

        var dev = win.findDevice(addr);
        if (!dev) {
            if (win.pendingLinkPair) {
                win.clearPendingPair();
                Bluetooth.pairTargetAddress = "";
                win.actionError = "Device is no longer available";
            }
            return;
        }

        if (win.pendingLinkPair) {
            if (!Bluetooth.agentActive) {
                win.clearPendingPair();
                Bluetooth.pairTargetAddress = "";
                win.actionError = "Pairing agent is starting — try again";
                Bluetooth.ensureAgent();
                return;
            }
            if (!dev.pairing && !Bluetooth.isPaired(dev))
                dev.pair();
            pairTimeout.restart();
            pairCheck.restart();
        } else if (!dev.connected && !win.deviceBusy(dev)) {
            dev.connect();
        }
    }

    function handlePaired(device) {
        if (!device)
            return;
        var addr = String(device.address || "");
        if (addr === "" || win.pendingPairAddress !== addr)
            return;
        if (!(device.paired || device.bonded))
            return;
        // Wait for BlueZ to finish pairing before linking; connecting during
        // the final pairing exchange produces links that drop a few seconds in.
        if (device.pairing)
            return;

        win.clearPendingPair();
        win.actionError = "";
        Bluetooth.clearPairPrompt();
        Bluetooth.pairTargetAddress = "";
        if (Bluetooth.discovering)
            win.stopScan();

        device.trusted = true;
        win.clearPostPair();
        win.postPairAddress = addr;
        // Let trust/bond settle before asking for profiles, then watch the link
        // for a few seconds and retry once if the device drops it early.
        postPairConnectTimer.interval = 500;
        postPairConnectTimer.restart();
    }

    function handlePairingChanged(device) {
        if (!device)
            return;
        var addr = String(device.address || "");
        if (!device.pairing && Bluetooth.pairPromptActive
                && ((addr !== "" && addr === Bluetooth.pairTargetAddress)
                    || (Bluetooth.pairTargetAddress === "" && Bluetooth.pairPromptDeviceName === Bluetooth.label(device))))
            Bluetooth.clearPairPrompt();

        if (addr === "" || win.pendingPairAddress !== addr)
            return;

        if (!device.pairing)
            pairCheck.restart();
    }

    function activateDevice(device) {
        if (!device || !Bluetooth.enabled)
            return;

        win.actionError = "";

        if (device.connected) {
            if (String(device.address || "") === win.postPairAddress)
                win.clearPostPair();
            device.disconnect();
            return;
        }

        if (win.deviceBusy(device))
            return;

        var addr = String(device.address || "");
        if (device.pairing || (addr !== "" && win.pendingPairAddress === addr)) {
            if (device.pairing)
                device.cancelPair();
            win.clearPendingPair();
            Bluetooth.pairTargetAddress = "";
            Bluetooth.clearPairPrompt();
            return;
        }

        if (device.blocked)
            device.blocked = false;

        if (device.paired || device.bonded) {
            win.beginLink(device, false);
            return;
        }

        if (addr === "")
            return;

        win.beginLink(device, true);
    }

    function toggleExpanded(device) {
        if (!device)
            return;
        var addr = String(device.address || "");
        if (addr === "")
            return;
        var idx = win.indexOfDevice(device);
        if (idx >= 0) {
            win.selectedIndex = idx;
            Qt.callLater(win.ensureSelectedVisible);
        }
        win.expandedAddress = win.expandedAddress === addr ? "" : addr;
        win.confirmForgetAddress = "";
        win.drawerButton = 0;
    }

    function indexOfDevice(device) {
        if (!device)
            return -1;
        var addr = String(device.address || "");
        var list = win.devices;
        for (var i = 0; i < list.length; i++) {
            if (list[i] && String(list[i].address || "") === addr)
                return i;
        }
        return -1;
    }

    function selectedDevice() {
        var list = win.devices;
        if (win.selectedIndex < 0 || win.selectedIndex >= list.length)
            return null;
        return list[win.selectedIndex];
    }

    function clampSelection() {
        var n = win.devices.length;
        if (n === 0) {
            win.selectedIndex = -1;
            win.drawerButton = 0;
            return;
        }
        if (win.selectedIndex < 0)
            win.selectedIndex = 0;
        else if (win.selectedIndex >= n)
            win.selectedIndex = n - 1;
    }

    function ensureSelectedVisible() {
        if (win.selectedIndex < 0)
            return;
        var item = deviceRepeater.itemAt(win.selectedIndex);
        if (!item)
            return;
        var top = item.y;
        var bottom = item.y + item.height;
        var viewTop = flick.contentY;
        var viewBottom = viewTop + flick.height;
        if (top < viewTop)
            flick.contentY = Math.max(0, top);
        else if (bottom > viewBottom) {
            var maxY = Math.max(0, flick.contentHeight - flick.height);
            flick.contentY = Math.min(maxY, bottom - flick.height);
        }
    }

    function moveSelection(delta) {
        var n = win.devices.length;
        if (n === 0) {
            win.selectedIndex = -1;
            return;
        }
        var cur = win.selectedIndex;
        if (cur < 0 || cur >= n)
            cur = 0;
        win.selectedIndex = Math.max(0, Math.min(n - 1, cur + delta));
        win.expandedAddress = "";
        win.confirmForgetAddress = "";
        win.actionError = "";
        win.drawerButton = 0;
        Qt.callLater(win.ensureSelectedVisible);
    }

    function cycleFocus(delta) {
        win.focusSection = win.focusSection === "list" ? "power" : "list";
        if (win.focusSection === "list")
            win.clampSelection();
    }

    function moveDrawerButton(delta) {
        var device = win.selectedDevice();
        if (!device || win.expandedAddress === "" || win.expandedAddress !== String(device.address || ""))
            return;
        if (!Bluetooth.isPaired(device)) {
            win.drawerButton = 0;
            return;
        }
        win.drawerButton = (win.drawerButton + delta + 2) % 2;
    }

    function pressDrawerButton() {
        var device = win.selectedDevice();
        if (!device)
            return;
        if (win.drawerButton === 1 && Bluetooth.isPaired(device))
            win.requestForget(device);
        else
            win.activateDevice(device);
    }

    function handleKey(event) {
        var key = event.key;

        if (key === Qt.Key_Escape) {
            if (win.expandedAddress !== "") {
                win.expandedAddress = "";
                win.confirmForgetAddress = "";
                win.drawerButton = 0;
            } else {
                win.close();
            }
            return true;
        }

        if (key === Qt.Key_Tab || key === Qt.Key_Backtab) {
            win.cycleFocus((key === Qt.Key_Backtab) ? -1 : 1);
            return true;
        }

        if (key === Qt.Key_O) {
            if (Bluetooth.available && !Bluetooth.blocked)
                Bluetooth.toggle();
            return true;
        }
        if (key === Qt.Key_R) {
            if (win.usable)
                win.startScan();
            return true;
        }

        if (key === Qt.Key_J || key === Qt.Key_Down) {
            if (win.focusSection === "list")
                win.moveSelection(1);
            return true;
        }
        if (key === Qt.Key_K || key === Qt.Key_Up) {
            if (win.focusSection === "list")
                win.moveSelection(-1);
            return true;
        }
        if (key === Qt.Key_H || key === Qt.Key_Left) {
            win.moveDrawerButton(-1);
            return true;
        }
        if (key === Qt.Key_L || key === Qt.Key_Right) {
            win.moveDrawerButton(1);
            return true;
        }
        if (key === Qt.Key_I || key === Qt.Key_Slash)
            return false;
        if (key === Qt.Key_Return || key === Qt.Key_Enter) {
            if (win.focusSection === "power") {
                if (Bluetooth.available && !Bluetooth.blocked)
                    Bluetooth.toggle();
                return true;
            }
            if (win.expandedAddress !== "")
                win.pressDrawerButton();
            else {
                var device = win.selectedDevice();
                if (device)
                    win.toggleExpanded(device);
            }
            return true;
        }
        return false;
    }

    function requestForget(device) {
        if (!device || !Bluetooth.isPaired(device))
            return;
        var addr = String(device.address || "");
        if (addr === "")
            return;

        var idx = win.indexOfDevice(device);
        if (idx >= 0)
            win.selectedIndex = idx;
        win.drawerButton = 1;

        if (win.confirmForgetAddress === addr) {
            win.confirmForgetAddress = "";
            win.expandedAddress = "";
            device.forget();
            return;
        }

        win.confirmForgetAddress = addr;
        forgetConfirmTimer.restart();
    }

    function toggle(owner) {
        if (win.open) {
            win.close();
            return;
        }

        if (owner) {
            var p = owner.mapToItem(null, owner.width / 2, 0);
            win.anchorX = p.x;
        }

        win.expandedAddress = "";
        win.confirmForgetAddress = "";
        if (!win.pairInProgress()) {
            win.clearPendingPair();
            Bluetooth.pairTargetAddress = "";
        }
        win.actionError = "";
        win.open = true;
    }

    function close() {
        if (!win.open)
            return;
        win.closeHeight = card.height;
        win.closeListHeight = flick.height;
        win.closing = true;
        win.open = false;
    }

    onOpenChanged: {
        if (win.open) {
            win.closing = false;
            closeCleanupTimer.stop();
            win.focusSection = "list";
            win.drawerButton = 0;
            win.clampSelection();
            if (Bluetooth.enabled)
                win.startScan();
            Qt.callLater(function () {
                win.clampSelection();
                win.ensureSelectedVisible();
                if (win.open)
                    card.forceActiveFocus();
            });
        } else {
            if (!win.closing) {
                win.closeHeight = card.height;
                win.closeListHeight = flick.height;
                win.closing = true;
            }
            closeCleanupTimer.restart();
        }
    }

    onDevicesChanged: {
        if (!win.open)
            return;
        win.clampSelection();
        Qt.callLater(win.ensureSelectedVisible);
    }

    Connections {
        target: Bluetooth

        function onEnabledChanged() {
            if (!Bluetooth.enabled) {
                win.expandedAddress = "";
                win.confirmForgetAddress = "";
                win.clearPendingPair();
                win.clearPostPair();
                Bluetooth.pairTargetAddress = "";
                Bluetooth.clearPairPrompt();
                win.actionError = "";
                scanTimer.stop();
            } else if (win.open) {
                win.startScan();
            }
        }

        function onDiscoveringChanged() {
            if (!Bluetooth.discovering)
                scanTimer.stop();
        }
    }

    visible: win.open || win.reveal > 0.001
    color: "transparent"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: win.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "nshell-bluetooth-panel"

    Behavior on reveal {
        NumberAnimation {
            duration: win.open ? Theme.durPanelOpen : Theme.durPanelClose
            easing.type: Theme.easeOut
        }
    }

    Timer {
        id: closeCleanupTimer
        interval: Theme.durPanelClose + 40
        repeat: false
        onTriggered: {
            if (win.open)
                return;
            win.expandedAddress = "";
            win.confirmForgetAddress = "";
            win.selectedIndex = -1;
            win.drawerButton = 0;
            win.focusSection = "list";
            scanTimer.stop();
            if (Bluetooth.enabled)
                Bluetooth.setDiscovering(false);
            if (!win.pairInProgress()) {
                win.actionError = "";
                win.clearPendingPair();
                Bluetooth.pairTargetAddress = "";
                Bluetooth.clearPairPrompt();
            }
            win.closing = false;
        }
    }

    Timer {
        id: scanTimer
        interval: 30000
        onTriggered: win.stopScan()
    }

    Timer {
        id: forgetConfirmTimer
        interval: 3000
        onTriggered: win.confirmForgetAddress = ""
    }

    Timer {
        id: linkStart
        interval: 180
        repeat: false
        onTriggered: win.runLink()
    }

    Timer {
        id: pairTimeout
        interval: 30000
        onTriggered: {
            if (Bluetooth.pairPromptActive) {
                pairTimeout.restart();
                return;
            }
            var addr = win.pendingPairAddress;
            if (addr === "")
                return;
            var dev = win.findDevice(addr);
            if (dev && dev.pairing)
                dev.cancelPair();
            win.clearPendingPair();
            Bluetooth.pairTargetAddress = "";
            Bluetooth.clearPairPrompt();
            win.actionError = "Pairing timed out";
        }
    }

    Timer {
        id: pairCheck
        interval: 1200
        onTriggered: {
            var addr = win.pendingPairAddress;
            if (addr === "")
                return;
            var dev = win.findDevice(addr);
            if (!dev) {
                win.clearPendingPair();
                Bluetooth.pairTargetAddress = "";
                Bluetooth.clearPairPrompt();
                return;
            }
            if (dev.paired || dev.bonded) {
                win.handlePaired(dev);
                return;
            }
            if (dev.pairing)
                return;

            win.clearPendingPair();
            Bluetooth.pairTargetAddress = "";
            Bluetooth.clearPairPrompt();
            win.actionError = "Could not pair with " + Bluetooth.label(dev);
        }
    }

    Timer {
        id: postPairConnectTimer
        interval: 500
        repeat: false
        onTriggered: {
            var addr = win.postPairAddress;
            if (addr === "")
                return;
            var dev = win.findDevice(addr);
            if (!dev) {
                win.clearPostPair();
                return;
            }
            if (dev.connected) {
                win.postPairBusyWaits = 0;
                win.postPairLinkUp = true;
                postPairStableTimer.restart();
                return;
            }
            if (win.deviceBusy(dev)) {
                if (win.postPairBusyWaits >= 3) {
                    win.clearPostPair();
                    return;
                }
                win.postPairBusyWaits += 1;
                postPairConnectTimer.interval = 1200;
                postPairConnectTimer.restart();
                return;
            }
            win.postPairBusyWaits = 0;
            if (win.postPairRetries >= 2) {
                win.clearPostPair();
                return;
            }
            win.postPairRetries += 1;
            dev.connect();
            postPairConnectTimer.interval = 1500;
            postPairConnectTimer.restart();
        }
    }

    Timer {
        id: postPairStableTimer
        interval: 6000
        repeat: false
        onTriggered: {
            var addr = win.postPairAddress;
            if (addr === "")
                return;
            var dev = win.findDevice(addr);
            if (dev && dev.connected) {
                win.clearPostPair();
            } else if (win.postPairRetries < 2) {
                postPairConnectTimer.interval = 900;
                postPairConnectTimer.restart();
            } else {
                win.clearPostPair();
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: win.close()
    }

    Rectangle {
        id: card

        width: win.panelWidth
        height: win.closing ? win.closeHeight : (win.centered ? Math.min(win.height - 48, col.implicitHeight + 24) : Math.min(win.height - win.barBottom - 24, col.implicitHeight + 24))
        radius: 10

        color: Qt.alpha(Theme.bg, .5)
        border.width: 1
        border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)
        opacity: win.reveal
        scale: win.centered ? 0.985 + 0.015 * win.reveal : 1
        transformOrigin: Item.Center
        focus: win.open
        clip: true

        x: win.centered ? Math.round((win.width - width) / 2) : Math.round(Math.max(6, Math.min(win.width - width - 6, win.barOffsetX + win.anchorX - width / 2)))
        y: win.centered ? Math.round((win.height - height) / 2) : Math.round(win.barBottom + 8 + 4 * (1 - win.reveal))

        Keys.onPressed: function (event) {
            if (win.handleKey(event))
                event.accepted = true;
        }

        MouseArea {
            anchors.fill: parent
            onClicked: {}
        }

        Column {
            id: col
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 12
            spacing: 8

            // ── header ──────────────────────────────────────────────
            Item {
                width: parent.width
                height: 24

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Bluetooth"
                    color: Theme.text
                    font.family: Theme.mono
                    font.pixelSize: 14
                    font.letterSpacing: 2
                    font.weight: Font.Medium
                    renderType: Text.NativeRendering
                }

                Item {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 22
                    height: 22

                    IconText {
                        anchors.centerIn: parent
                        text: "close"
                        font.pixelSize: 14
                        color: closeArea.containsMouse ? Theme.urgent : Theme.subtext

                        Behavior on color {
                            ColorAnimation {
                                duration: Theme.durHover
                            }
                        }
                    }

                    MouseArea {
                        id: closeArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.close()
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
            }

            // ── current status ──────────────────────────────────────
            Item {
                width: parent.width
                height: 40

                IconText {
                    id: statusIcon
                    anchors.left: parent.left
                    anchors.leftMargin: 2
                    anchors.verticalCenter: parent.verticalCenter
                    text: Bluetooth.icon
                    font.pixelSize: 22
                    color: Bluetooth.connected ? Theme.accent : Qt.rgba(Theme.subtext.r, Theme.subtext.g, Theme.subtext.b, 0.7)
                }

                Column {
                    anchors.left: statusIcon.right
                    anchors.leftMargin: 10
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1

                    Text {
                        width: parent.width
                        text: {
                            if (!Bluetooth.available)
                                return "No Bluetooth adapter";
                            if (Bluetooth.adapter && Bluetooth.adapter.name)
                                return Bluetooth.adapter.name;
                            return "Bluetooth";
                        }
                        color: Theme.text
                        font.family: Theme.mono
                        font.pixelSize: 14
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                        renderType: Text.NativeRendering
                    }

                    Text {
                        width: parent.width
                        text: {
                            if (!Bluetooth.available)
                                return "Unavailable";
                            if (Bluetooth.blocked)
                                return "Blocked";
                            if (!Bluetooth.enabled)
                                return "Off";
                            if (Bluetooth.connectedCount > 0)
                                return "On · " + Bluetooth.connectedCount + " connected";
                            return "On · ready";
                        }
                        color: Theme.subtext
                        font.family: Theme.mono
                        font.pixelSize: 11
                        elide: Text.ElideRight
                        renderType: Text.NativeRendering
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                visible: Bluetooth.available
                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
            }

            // ── Bluetooth power toggle ──────────────────────────────
            Item {
                width: parent.width
                height: 28
                visible: Bluetooth.available

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Bluetooth"
                    color: Theme.text
                    font.family: Theme.mono
                    font.pixelSize: 12
                    renderType: Text.NativeRendering
                }

                Text {
                    anchors.right: btSwitch.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: Bluetooth.blocked ? "Blocked" : (Bluetooth.enabled ? "On" : "Off")
                    color: Theme.subtext
                    font.family: Theme.mono
                    font.pixelSize: 11
                    renderType: Text.NativeRendering
                }

                Rectangle {
                    id: btSwitch

                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 40
                    height: 20
                    radius: 10
                    readonly property bool focused: win.focusSection === "power"
                    color: Bluetooth.enabled ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22) : Theme.surface
                    border.width: 1
                    border.color: focused ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.85) : (Bluetooth.enabled ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.7) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.15))
                    opacity: !Bluetooth.available || Bluetooth.blocked ? 0.45 : 1

                    Behavior on color {
                        ColorAnimation {
                            duration: Theme.durHover
                        }
                    }

                    Rectangle {
                        width: 14
                        height: 14
                        radius: 7
                        anchors.verticalCenter: parent.verticalCenter
                        x: Bluetooth.enabled ? parent.width - width - 3 : 3
                        color: Bluetooth.enabled ? Theme.accent : Theme.subtext

                        Behavior on x {
                            NumberAnimation {
                                duration: 150
                                easing.type: Easing.OutCubic
                            }
                        }

                        Behavior on color {
                            ColorAnimation {
                                duration: Theme.durHover
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: Bluetooth.available && !Bluetooth.blocked
                        hoverEnabled: true
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: Bluetooth.toggle()
                    }
                }
            }

            // ── status message when no list can be shown ────────────
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                visible: !win.usable
                topPadding: 4
                bottomPadding: 4
                text: !Bluetooth.available ? "No Bluetooth adapter" : (Bluetooth.blocked ? "Bluetooth is blocked" : "Bluetooth is off")
                color: Qt.rgba(Theme.subtext.r, Theme.subtext.g, Theme.subtext.b, 0.65)
                font.family: Theme.mono
                font.pixelSize: 11
                renderType: Text.NativeRendering
            }

            // ── device list label + scan ────────────────────────────
            Item {
                width: parent.width
                height: 16
                visible: win.usable

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "DEVICES"
                    color: Theme.subtext
                    font.family: Theme.mono
                    font.pixelSize: 10
                    font.letterSpacing: 1
                    renderType: Text.NativeRendering
                }

                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: Bluetooth.discovering ? "scanning…" : "scan"
                    color: scanArea.containsMouse ? Theme.accent : Theme.subtext
                    font.family: Theme.mono
                    font.pixelSize: 11
                    renderType: Text.NativeRendering

                    MouseArea {
                        id: scanArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.toggleScan()
                    }
                }
            }

            // ── device list ─────────────────────────────────────────
            Flickable {
                id: flick
                width: parent.width
                height: win.closing ? win.closeListHeight : (win.usable ? Math.min(listCol.implicitHeight, win.listCap) : 0)
                visible: win.usable

                Behavior on height {
                    enabled: win.open && !win.closing && win.reveal >= 0.999
                    NumberAnimation {
                        duration: Theme.anim
                        easing.type: Theme.easeOut
                    }
                }

                contentWidth: width
                contentHeight: listCol.implicitHeight
                clip: true
                interactive: listCol.implicitHeight > win.listCap
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.VerticalFlick

                Column {
                    id: listCol
                    width: flick.width
                    spacing: 4

                    Repeater {
                        id: deviceRepeater
                        model: win.devices

                        delegate: Rectangle {
                            id: row
                            required property var modelData
                            required property int index

                            readonly property var device: row.modelData
                            readonly property string addr: row.device ? String(row.device.address || "") : ""
                            readonly property bool connected: row.device ? row.device.connected === true : false
                            readonly property bool paired: Bluetooth.isPaired(row.device)
                            readonly property bool pairingNow: row.device ? (row.device.pairing === true || (row.addr !== "" && win.pendingPairAddress === row.addr)) : false
                            readonly property bool expanded: row.addr !== "" && win.expandedAddress === row.addr
                            readonly property bool selected: win.selectedIndex === row.index
                            readonly property string battery: Bluetooth.batteryText(row.device)
                            readonly property string stateText: win.deviceStateText(row.device)
                            readonly property bool hovered: rowHover.hovered || headerArea.containsMouse

                            width: listCol.width
                            height: header.height + (row.expanded ? drawer.height + 8 : 0)
                            radius: 8
                            clip: true
                            color: row.connected ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.10) : (row.selected ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12) : (row.hovered ? Qt.alpha(Theme.surfaceHigh, .5) : Qt.alpha(Theme.surface, .5)))
                            border.width: 1
                            border.color: row.selected ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.8) : (row.connected ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.5) : (row.hovered || row.expanded ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.4) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)))

                            Behavior on color {
                                ColorAnimation {
                                    duration: Theme.durHover
                                }
                            }

                            Behavior on height {
                                NumberAnimation {
                                    duration: 150
                                    easing.type: Easing.OutCubic
                                }
                            }

                            HoverHandler {
                                id: rowHover
                            }

                            Connections {
                                target: row.device

                                function onPairedChanged() {
                                    win.handlePaired(row.device);
                                }

                                function onBondedChanged() {
                                    win.handlePaired(row.device);
                                }

                                function onPairingChanged() {
                                    win.handlePairingChanged(row.device);
                                }

                                function onConnectedChanged() {
                                    if (!row.device || win.postPairAddress !== row.addr)
                                        return;
                                    if (row.device.connected) {
                                        win.postPairBusyWaits = 0;
                                        win.postPairLinkUp = true;
                                        postPairConnectTimer.stop();
                                        postPairStableTimer.restart();
                                    } else if (win.postPairLinkUp) {
                                        win.postPairLinkUp = false;
                                        postPairStableTimer.stop();
                                        if (win.postPairRetries < 2) {
                                            postPairConnectTimer.interval = 900;
                                            postPairConnectTimer.restart();
                                        } else {
                                            win.clearPostPair();
                                        }
                                    }
                                }
                            }

                            Item {
                                id: header
                                width: parent.width
                                height: 44

                                IconText {
                                    id: deviceIcon
                                    anchors.left: parent.left
                                    anchors.leftMargin: 9
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: row.pairingNow || (row.device && row.device.state === QBluetooth.BluetoothDeviceState.Connecting) ? "bluetooth_searching" : Bluetooth.deviceIcon(row.device)
                                    font.pixelSize: 16
                                    color: row.connected || row.pairingNow ? Theme.accent : Theme.subtext
                                }

                                Column {
                                    anchors.left: deviceIcon.right
                                    anchors.leftMargin: 8
                                    anchors.right: statusRow.left
                                    anchors.rightMargin: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 1

                                    Text {
                                        width: parent.width
                                        text: Bluetooth.label(row.device)
                                        color: row.connected ? Theme.accent : Theme.text
                                        font.family: Theme.mono
                                        font.pixelSize: 13
                                        font.weight: row.connected ? Font.Medium : Font.Normal
                                        elide: Text.ElideRight
                                        renderType: Text.NativeRendering
                                    }

                                    Text {
                                        width: parent.width
                                        text: row.stateText
                                        color: Theme.subtext
                                        font.family: Theme.mono
                                        font.pixelSize: 10
                                        elide: Text.ElideRight
                                        renderType: Text.NativeRendering
                                    }
                                }

                                Row {
                                    id: statusRow
                                    anchors.right: chevron.left
                                    anchors.rightMargin: 4
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 5

                                    Text {
                                        visible: row.paired && !row.connected && !row.pairingNow
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "paired"
                                        color: Theme.subtext
                                        font.family: Theme.mono
                                        font.pixelSize: 9
                                        renderType: Text.NativeRendering
                                    }

                                    Text {
                                        visible: row.battery !== ""
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: row.battery
                                        color: row.connected ? Theme.accent : Theme.subtext
                                        font.family: Theme.mono
                                        font.pixelSize: 10
                                        renderType: Text.NativeRendering
                                    }
                                }

                                Item {
                                    id: chevron
                                    anchors.right: parent.right
                                    anchors.rightMargin: 4
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 24
                                    height: 22

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 6
                                        color: chevronArea.containsMouse || row.expanded ? Qt.alpha(Theme.surfaceHigh, .5) : "transparent"
                                        border.width: 1
                                        border.color: chevronArea.containsMouse || row.expanded ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.45) : "transparent"

                                        Behavior on color {
                                            ColorAnimation {
                                                duration: Theme.durHover
                                            }
                                        }
                                    }

                                    IconText {
                                        anchors.centerIn: parent
                                        text: row.expanded ? "expand_less" : "expand_more"
                                        font.pixelSize: 16
                                        color: row.expanded || chevronArea.containsMouse ? Theme.accent : Theme.subtext
                                    }

                                    MouseArea {
                                        id: chevronArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: win.toggleExpanded(row.device)
                                    }
                                }

                                MouseArea {
                                    id: headerArea
                                    anchors.left: parent.left
                                    anchors.right: chevron.left
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    hoverEnabled: true
                                    cursorShape: win.deviceBusy(row.device) ? Qt.BusyCursor : Qt.PointingHandCursor
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton

                                    onClicked: function (mouse) {
                                        if (mouse.button === Qt.RightButton)
                                            win.toggleExpanded(row.device);
                                        else
                                            win.activateDevice(row.device);
                                    }
                                }
                            }

                            Rectangle {
                                id: drawer
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: header.bottom
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                height: visible ? drawerCol.implicitHeight + 16 : 0
                                visible: row.expanded
                                radius: 6
                                color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.42)
                                border.width: 1
                                border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22)
                                clip: true

                                Column {
                                    id: drawerCol
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.margins: 8
                                    spacing: 6

                                    Column {
                                        width: parent.width
                                        spacing: 2

                                        Item {
                                            width: parent.width
                                            height: 15

                                            Text {
                                                anchors.left: parent.left
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: 64
                                                text: "Type"
                                                color: Theme.subtext
                                                font.family: Theme.mono
                                                font.pixelSize: 10
                                                font.letterSpacing: 0.6
                                                renderType: Text.NativeRendering
                                            }

                                            Text {
                                                anchors.left: parent.left
                                                anchors.leftMargin: 68
                                                anchors.right: parent.right
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: Bluetooth.typeLabel(row.device)
                                                color: Theme.text
                                                font.family: Theme.mono
                                                font.pixelSize: 11
                                                elide: Text.ElideRight
                                                renderType: Text.NativeRendering
                                            }
                                        }

                                        Item {
                                            width: parent.width
                                            height: 15

                                            Text {
                                                anchors.left: parent.left
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: 64
                                                text: "Address"
                                                color: Theme.subtext
                                                font.family: Theme.mono
                                                font.pixelSize: 10
                                                font.letterSpacing: 0.6
                                                renderType: Text.NativeRendering
                                            }

                                            Text {
                                                anchors.left: parent.left
                                                anchors.leftMargin: 68
                                                anchors.right: parent.right
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: row.addr
                                                color: Theme.text
                                                font.family: Theme.mono
                                                font.pixelSize: 11
                                                elide: Text.ElideRight
                                                renderType: Text.NativeRendering
                                            }
                                        }

                                        Item {
                                            width: parent.width
                                            height: 15
                                            visible: row.battery !== ""

                                            Text {
                                                anchors.left: parent.left
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: 64
                                                text: "Battery"
                                                color: Theme.subtext
                                                font.family: Theme.mono
                                                font.pixelSize: 10
                                                font.letterSpacing: 0.6
                                                renderType: Text.NativeRendering
                                            }

                                            Text {
                                                anchors.left: parent.left
                                                anchors.leftMargin: 68
                                                anchors.right: parent.right
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: row.battery
                                                color: Theme.text
                                                font.family: Theme.mono
                                                font.pixelSize: 11
                                                elide: Text.ElideRight
                                                renderType: Text.NativeRendering
                                            }
                                        }

                                        Item {
                                            width: parent.width
                                            height: 15

                                            Text {
                                                anchors.left: parent.left
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: 64
                                                text: "Status"
                                                color: Theme.subtext
                                                font.family: Theme.mono
                                                font.pixelSize: 10
                                                font.letterSpacing: 0.6
                                                renderType: Text.NativeRendering
                                            }

                                            Text {
                                                anchors.left: parent.left
                                                anchors.leftMargin: 68
                                                anchors.right: parent.right
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: row.stateText
                                                color: Theme.text
                                                font.family: Theme.mono
                                                font.pixelSize: 11
                                                elide: Text.ElideRight
                                                renderType: Text.NativeRendering
                                            }
                                        }
                                    }

                                    Row {
                                        width: parent.width
                                        height: 26
                                        spacing: 6

                                        Rectangle {
                                            readonly property bool focused: row.expanded && win.drawerButton === 0
                                            width: row.paired ? (parent.width - 6) / 2 : parent.width
                                            height: parent.height
                                            radius: 6
                                            color: primaryActionArea.containsMouse && primaryActionArea.enabled ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.26) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, focused ? 0.20 : 0.14)
                                            border.width: 1
                                            border.color: focused ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.85) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.45)
                                            opacity: primaryActionArea.enabled ? 1 : 0.55

                                            Text {
                                                anchors.centerIn: parent
                                                text: win.actionLabel(row.device)
                                                color: Theme.accent
                                                font.family: Theme.mono
                                                font.pixelSize: 11
                                                renderType: Text.NativeRendering
                                            }

                                            MouseArea {
                                                id: primaryActionArea
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                enabled: !win.deviceBusy(row.device)
                                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                                onClicked: {
                                                    win.drawerButton = 0;
                                                    win.activateDevice(row.device);
                                                }
                                            }
                                        }

                                        Rectangle {
                                            id: forgetButton
                                            readonly property bool focused: row.expanded && win.drawerButton === 1
                                            visible: row.paired
                                            width: visible ? (parent.width - 6) / 2 : 0
                                            height: parent.height
                                            radius: 6
                                            color: forgetArea.containsMouse ? Qt.rgba(Theme.urgent.r, Theme.urgent.g, Theme.urgent.b, 0.22) : Theme.surface
                                            border.width: 1
                                            border.color: win.confirmForgetAddress === row.addr ? Qt.rgba(Theme.urgent.r, Theme.urgent.g, Theme.urgent.b, 0.7) : (forgetButton.focused ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.85) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.2))

                                            Text {
                                                anchors.centerIn: parent
                                                text: win.confirmForgetAddress === row.addr ? "Confirm" : "Forget"
                                                color: (forgetArea.containsMouse || forgetButton.focused) ? Theme.urgent : Theme.text
                                                font.family: Theme.mono
                                                font.pixelSize: 11
                                                renderType: Text.NativeRendering
                                            }

                                            MouseArea {
                                                id: forgetArea
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: win.requestForget(row.device)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        visible: win.devices.length === 0
                        width: listCol.width
                        horizontalAlignment: Text.AlignHCenter
                        topPadding: 8
                        bottomPadding: 8
                        text: Bluetooth.discovering ? "Scanning…" : "No devices found"
                        color: Qt.rgba(Theme.subtext.r, Theme.subtext.g, Theme.subtext.b, 0.65)
                        font.family: Theme.mono
                        font.pixelSize: 11
                        renderType: Text.NativeRendering
                    }
                }
            }

            Text {
                visible: win.actionError !== ""
                width: parent.width
                text: win.actionError
                color: Theme.urgent
                font.family: Theme.mono
                font.pixelSize: 11
                wrapMode: Text.Wrap
                renderType: Text.NativeRendering
            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: "tab power · jk move · enter open · hl buttons · r scan · o bluetooth · esc close"
                color: Qt.rgba(Theme.subtext.r, Theme.subtext.g, Theme.subtext.b, 0.55)
                font.family: Theme.mono
                font.pixelSize: 9
                elide: Text.ElideRight
                renderType: Text.NativeRendering
            }
        }
    }
}
