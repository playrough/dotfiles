import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Networking as QNet
import qs.services
import qs.components
import qs.theme

PanelWindow {
    id: win

    property var barWindow: null
    property real anchorX: 0
    property bool open: false
    property bool centered: false

    property bool savedOnly: false
    property string expandedName: ""
    property string confirmForgetName: ""
    property string actionError: ""

    property var pendingNetwork: null
    property string pendingSsid: ""

    property string passwordSsid: ""
    property string passwordText: ""
    property string passwordError: ""

    property string savedPasswordSsid: ""
    property string savedPasswordValue: ""
    property string savedPasswordError: ""
    property bool savedPasswordLoading: false

    property int selectedIndex: -1
    property int drawerButton: 0
    property int drawerScrollTicks: 0

    readonly property real barOffsetX: win.barWindow ? (win.width - win.barWindow.width) / 2 : 0
    readonly property real barOffsetY: win.barWindow ? win.barWindow.margins.top : 12
    readonly property real barBottom: win.barOffsetY + (win.barWindow ? win.barWindow.height : 36)
    readonly property int panelWidth: 340
    readonly property int listCap: Math.max(120, Math.min(220, win.height - 420))

    readonly property var networks: Network.networks
    readonly property var shownNetworks: {
        var src = win.networks;
        var out = [];
        for (var i = 0; i < src.length; i++) {
            var n = src[i];
            if (!n)
                continue;
            if (win.savedOnly && n.known !== true)
                continue;
            out.push(n);
        }
        return out;
    }
    readonly property int savedCount: {
        var count = 0;
        var src = win.networks;
        for (var i = 0; i < src.length; i++) {
            if (src[i] && src[i].known === true)
                count++;
        }
        return count;
    }
    readonly property bool connecting: win.pendingNetwork !== null && win.pendingNetwork.state === QNet.ConnectionState.Connecting

    readonly property var detailRows: {
        var rows = [];
        if (Network.kind === "wifi")
            rows.push({
                label: "Type",
                value: "Wi-Fi"
            });
        else if (Network.kind === "ethernet")
            rows.push({
                label: "Type",
                value: "Ethernet"
            });

        if (Network.interfaceName.length > 0)
            rows.push({
                label: "Interface",
                value: Network.interfaceName
            });
        if (Network.macAddress.length > 0)
            rows.push({
                label: "MAC address",
                value: Network.macAddress
            });
        if (Network.ipv4.length > 0)
            rows.push({
                label: "IPv4",
                value: Network.ipv4
            });
        if (Network.ipv6.length > 0)
            rows.push({
                label: "IPv6",
                value: win.splitIpv6(Network.ipv6)
            });
        if (Network.kind === "ethernet" && Network.linkSpeed > 0)
            rows.push({
                label: "Link speed",
                value: Network.linkSpeed + " Mbps"
            });

        return rows;
    }

    function splitIpv6(value) {
        var text = String(value || "");
        if (text.length <= 20)
            return text;

        var mid = Math.floor(text.length / 2);
        var cut = -1;
        for (var d = 0; d <= mid; d++) {
            var left = mid - d;
            var right = mid + d;
            if (left > 0 && left < text.length - 1 && text.charAt(left) === ":") {
                cut = left + 1;
                break;
            }
            if (right > 0 && right < text.length - 1 && text.charAt(right) === ":") {
                cut = right + 1;
                break;
            }
        }
        if (cut <= 0 || cut >= text.length)
            cut = mid;

        return text.slice(0, cut) + "\n" + text.slice(cut);
    }

    property bool closing: false
    property real closeHeight: 0
    property real closeListHeight: 0
    property real reveal: win.open ? 1 : 0
    property bool closeInstant: false

    function toggle(owner) {
        if (win.open) {
            win.close();
            return;
        }

        if (owner) {
            var p = owner.mapToItem(null, owner.width / 2, 0);
            win.anchorX = p.x;
        }

        win.savedOnly = false;
        win.expandedName = "";
        win.confirmForgetName = "";
        win.actionError = "";
        win.pendingNetwork = null;
        win.pendingSsid = "";
        win.passwordSsid = "";
        win.passwordText = "";
        win.passwordError = "";
        win.clearSavedPassword();

        win.open = true;
        Network.panelOpened(true);
    }

    function close(instant) {
        if (!win.open)
            return;
        win.closeHeight = card.height;
        win.closeListHeight = flick.height;
        win.closing = true;
        if (instant === true) {
            win.closeInstant = true;
            win.open = false;
            win.closeInstant = false;
        } else {
            win.open = false;
        }
    }

    function clearPassword() {
        win.passwordSsid = "";
        win.passwordText = "";
        win.passwordError = "";
        win.pendingNetwork = null;
        win.pendingSsid = "";
        passwordInput.text = "";
        if (win.open)
            Qt.callLater(function () {
                if (win.open)
                    card.forceActiveFocus();
            });
    }

    function cancelPassword() {
        win.clearPassword();
    }

    function clearSavedPassword() {
        win.savedPasswordSsid = "";
        win.savedPasswordValue = "";
        win.savedPasswordError = "";
        win.savedPasswordLoading = false;
    }

    function toggleSavedPassword(net) {
        if (!net || net.known !== true)
            return;

        var ssid = net.name || "";
        if (win.savedPasswordSsid === ssid) {
            win.clearSavedPassword();
            return;
        }

        win.savedPasswordSsid = ssid;
        win.savedPasswordValue = "";
        win.savedPasswordError = "";
        win.savedPasswordLoading = Network.needsPassword(net);

        if (!Network.needsPassword(net))
            return;

        Network.fetchSavedPassword(ssid);
        Qt.callLater(function () {
            if (win.open && win.expandedName === ssid)
                win.scheduleDrawerScroll();
        });
    }

    function indexOfNetwork(net) {
        if (!net)
            return -1;
        var ssid = net.name || "";
        var list = win.shownNetworks;
        for (var i = 0; i < list.length; i++) {
            if (list[i] && (list[i].name || "") === ssid)
                return i;
        }
        return -1;
    }

    function selectedNetwork() {
        var list = win.shownNetworks;
        if (win.selectedIndex < 0 || win.selectedIndex >= list.length)
            return null;
        return list[win.selectedIndex];
    }

    function clampSelection() {
        var n = win.shownNetworks.length;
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
        var item = networkRepeater.itemAt(win.selectedIndex);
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

    function scheduleDrawerScroll() {
        win.drawerScrollTicks = 12;
        win.ensureSelectedVisible();
        drawerScrollTimer.restart();
    }

    function switchTab(saved) {
        if (win.savedOnly === saved)
            return;
        win.savedOnly = saved;
        win.expandedName = "";
        win.confirmForgetName = "";
        win.actionError = "";
        win.drawerButton = 0;
        win.clearSavedPassword();
        win.selectedIndex = 0;
        Qt.callLater(function () {
            win.clampSelection();
            win.ensureSelectedVisible();
        });
    }

    function moveSelection(delta) {
        var n = win.shownNetworks.length;
        if (n === 0) {
            win.selectedIndex = -1;
            return;
        }
        var cur = win.selectedIndex;
        if (cur < 0 || cur >= n)
            cur = 0;
        win.selectedIndex = Math.max(0, Math.min(n - 1, cur + delta));
        win.expandedName = "";
        win.confirmForgetName = "";
        win.actionError = "";
        win.drawerButton = 0;
        win.clearSavedPassword();
        Qt.callLater(win.ensureSelectedVisible);
    }

    function moveDrawerButton(delta) {
        var net = win.selectedNetwork();
        if (!net || win.expandedName === "" || win.expandedName !== (net.name || ""))
            return;
        if (net.known !== true) {
            win.drawerButton = 0;
            return;
        }
        win.drawerButton = (win.drawerButton + delta + 2) % 2;
    }

    function pressDrawerButton() {
        var net = win.selectedNetwork();
        if (!net)
            return;
        if (win.drawerButton === 1 && net.known === true)
            win.requestForget(net);
        else
            win.connectNetwork(net);
    }

    function enterPasswordFocus(clear) {
        if (win.passwordSsid === "")
            return;
        passwordInput.forceActiveFocus();
        if (clear === true) {
            win.passwordText = "";
            win.passwordError = "";
            passwordInput.text = "";
        }
    }

    function leavePasswordFocus() {
        if (win.open)
            card.forceActiveFocus();
    }

    function handleKey(event) {
        var key = event.key;

        if (key === Qt.Key_Escape) {
            if (win.passwordSsid !== "")
                win.cancelPassword();
            else if (win.expandedName !== "") {
                win.expandedName = "";
                win.confirmForgetName = "";
                win.drawerButton = 0;
            } else {
                win.close();
            }
            return true;
        }

        if (key === Qt.Key_Tab || key === Qt.Key_Backtab) {
            win.switchTab(!win.savedOnly);
            return true;
        }

        if (key === Qt.Key_O) {
            if (Network.hasWifi && Network.wifiHardwareEnabled)
                Network.toggleWifi();
            return true;
        }
        if (key === Qt.Key_R) {
            if (Network.hasWifi && Network.wifiEnabled)
                Network.scan();
            return true;
        }

        if (key === Qt.Key_J || key === Qt.Key_Down) {
            if (win.passwordSsid === "")
                win.moveSelection(1);
            return true;
        }
        if (key === Qt.Key_K || key === Qt.Key_Up) {
            if (win.passwordSsid === "")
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
        if (key === Qt.Key_Return || key === Qt.Key_Enter) {
            if (win.passwordSsid !== "")
                return false;
            if (win.expandedName !== "")
                win.pressDrawerButton();
            else {
                var net = win.selectedNetwork();
                if (net)
                    win.toggleExpanded(net);
            }
            return true;
        }
        if (key === Qt.Key_I) {
            win.enterPasswordFocus(false);
            return win.passwordSsid !== "";
        }
        if (key === Qt.Key_Slash) {
            win.enterPasswordFocus(true);
            return win.passwordSsid !== "";
        }
        if (key === Qt.Key_E) {
            var expandedNet = win.selectedNetwork();
            if (expandedNet && expandedNet.known === true && win.expandedName === (expandedNet.name || "") && Network.needsPassword(expandedNet)) {
                win.toggleSavedPassword(expandedNet);
                return true;
            }
            return false;
        }
        return false;
    }

    function beginPassword(net) {
        if (!net)
            return;

        win.pendingNetwork = net;
        win.pendingSsid = net.name || "";
        win.passwordSsid = net.name || "";
        win.passwordText = "";
        win.passwordError = "";
        passwordInput.text = "";

        Qt.callLater(function () {
            if (win.passwordSsid !== "" && passwordInput.visible)
                passwordInput.forceActiveFocus();
        });
    }

    function submitPassword() {
        if (!win.pendingNetwork || win.passwordSsid === "" || win.passwordText === "")
            return;
        if (win.pendingNetwork.state === QNet.ConnectionState.Connecting)
            return;

        win.passwordError = "";
        win.pendingNetwork.connectWithPsk(win.passwordText);
    }

    function connectNetwork(net) {
        if (!net)
            return;

        win.actionError = "";
        win.confirmForgetName = "";

        if (net.connected) {
            net.disconnect();
            return;
        }

        if (!net.known && Network.needsPassword(net)) {
            win.expandedName = net.name || "";
            Qt.callLater(function () {
                if (win.open && win.expandedName !== "")
                    win.scheduleDrawerScroll();
            });

            if (!Network.supportsPsk(net)) {
                win.actionError = "This network type needs system Wi-Fi settings";
                win.pendingNetwork = null;
                win.pendingSsid = "";
                return;
            }

            win.beginPassword(net);
            return;
        }

        win.pendingNetwork = net;
        win.pendingSsid = net.name || "";
        net.connect();
    }

    function toggleExpanded(net) {
        if (!net)
            return;
        var idx = win.indexOfNetwork(net);
        if (idx >= 0) {
            win.selectedIndex = idx;
            Qt.callLater(win.ensureSelectedVisible);
        }
        var name = net.name || "";
        win.expandedName = win.expandedName === name ? "" : name;
        win.confirmForgetName = "";
        win.drawerButton = 0;
        win.clearSavedPassword();
        if (win.expandedName !== "") {
            Qt.callLater(function () {
                if (win.open && win.expandedName !== "")
                    win.scheduleDrawerScroll();
            });
        }
    }

    function requestForget(net) {
        if (!net || net.known !== true)
            return;

        var idx = win.indexOfNetwork(net);
        if (idx >= 0)
            win.selectedIndex = idx;
        win.drawerButton = 1;

        var name = net.name || "";
        if (win.confirmForgetName === name) {
            win.confirmForgetName = "";
            win.expandedName = "";
            win.clearSavedPassword();
            net.forget();
            return;
        }

        win.confirmForgetName = name;
        forgetConfirmTimer.restart();
    }

    onShownNetworksChanged: {
        win.clampSelection();
        Qt.callLater(win.ensureSelectedVisible);
    }

    onOpenChanged: {
        if (win.open) {
            win.closing = false;
            closeCleanupTimer.stop();
            win.clampSelection();
            win.drawerButton = 0;
            Qt.callLater(function () {
                win.clampSelection();
                win.ensureSelectedVisible();
                if (win.open && win.passwordSsid === "")
                    card.forceActiveFocus();
            });
        } else {
            if (!win.closing) {
                win.closeHeight = card.height;
                win.closeListHeight = flick.height;
                win.closing = true;
            }
            win.clearSavedPassword();
            closeCleanupTimer.restart();
        }
    }

    Connections {
        target: win.pendingNetwork
        function onConnectedChanged() {
            var n = win.pendingNetwork;
            if (n && n.connected === true) {
                win.clearPassword();
                win.actionError = "";
            }
        }
        function onConnectionFailed(reason) {
            var n = win.pendingNetwork;
            var ssid = n ? (n.name || "network") : (win.pendingSsid || "network");
            var msg = "Connection failed";

            if (reason === QNet.ConnectionFailReason.NoSecrets)
                msg = "Password required";
            else if (reason === QNet.ConnectionFailReason.WifiAuthTimeout || reason === QNet.ConnectionFailReason.WifiClientFailed || reason === QNet.ConnectionFailReason.WifiClientDisconnected)
                msg = "Wrong password or connection failed";

            if (win.passwordSsid !== "") {
                win.passwordError = msg;
                win.passwordText = "";
                passwordInput.text = "";
                Qt.callLater(function () {
                    if (win.passwordSsid !== "" && passwordInput.visible)
                        passwordInput.forceActiveFocus();
                });
            } else {
                win.actionError = "Could not connect to " + ssid + " · " + msg;
                win.pendingNetwork = null;
            }
        }
    }

    Connections {
        target: Network
        function onSavedPasswordResult(ssid, password, error) {
            if (!win.open || win.savedPasswordSsid !== ssid)
                return;

            win.savedPasswordLoading = false;
            if (error !== "") {
                win.savedPasswordValue = "";
                win.savedPasswordError = error;
            } else {
                win.savedPasswordValue = password;
                win.savedPasswordError = "";
            }
            Qt.callLater(function () {
                if (win.open && win.expandedName === ssid)
                    win.scheduleDrawerScroll();
            });
        }
        function onWifiEnabledChanged() {
            if (!Network.wifiEnabled) {
                win.expandedName = "";
                win.confirmForgetName = "";
                win.passwordSsid = "";
                win.passwordText = "";
                win.passwordError = "";
                win.pendingNetwork = null;
                win.selectedIndex = -1;
                win.drawerButton = 0;
                win.clearSavedPassword();
            } else if (win.open) {
                win.selectedIndex = 0;
                Qt.callLater(win.ensureSelectedVisible);
            }
        }
    }

    visible: win.open || win.reveal > Theme.panelRevealCutoff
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
    WlrLayershell.namespace: "nshell-network-panel"

    Behavior on reveal {
        enabled: !win.closeInstant

        NumberAnimation {
            duration: win.open ? Theme.durPanelOpen : Theme.durPanelClose
            easing.type: win.open ? Theme.easePanelOpen : Theme.easePanelClose
        }
    }

    Timer {
        id: closeCleanupTimer
        interval: Theme.durPanelClose + 40
        repeat: false
        onTriggered: {
            if (win.open)
                return;
            win.savedOnly = false;
            win.expandedName = "";
            win.confirmForgetName = "";
            win.actionError = "";
            win.passwordSsid = "";
            win.passwordText = "";
            win.passwordError = "";
            win.pendingNetwork = null;
            win.pendingSsid = "";
            win.selectedIndex = -1;
            win.drawerButton = 0;
            win.clearSavedPassword();
            passwordInput.text = "";
            Network.panelOpened(false);
            win.closing = false;
        }
    }

    Timer {
        id: forgetConfirmTimer
        interval: 3000
        onTriggered: win.confirmForgetName = ""
    }

    Timer {
        id: drawerScrollTimer
        interval: 16
        repeat: true
        onTriggered: {
            if (!win.open || win.expandedName === "" || win.drawerScrollTicks <= 0) {
                win.drawerScrollTicks = 0;
                stop();
                return;
            }
            win.drawerScrollTicks--;
            win.ensureSelectedVisible();
            if (win.drawerScrollTicks <= 0)
                stop();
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

        color: Theme.panelBg
        border.width: 1
        border.color: Qt.alpha(Theme.accent, 0.35)
        opacity: win.reveal
        scale: Theme.panelScaleFrom + (1 - Theme.panelScaleFrom) * win.reveal
        transformOrigin: Item.Center
        focus: win.open
        clip: true

        x: win.centered ? Math.round((win.width - width) / 2) : Math.round(Math.max(6, Math.min(win.width - width - 6, win.barOffsetX + win.anchorX - width / 2)))
        y: win.centered ? Math.round((win.height - height) / 2) + Theme.panelSlide * (1 - win.reveal) : Math.round(win.barBottom + 8 + Theme.panelSlide * (1 - win.reveal))

        Keys.onPressed: function (event) {
            if (passwordInput.activeFocus)
                return;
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
                    text: "Network"
                    color: Theme.textSoft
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
                        color: closeArea.containsMouse ? Theme.urgent : Theme.subtextSoft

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
                color: Qt.alpha(Theme.accent, 0.18)
            }

            // ── current status ──────────────────────────────────────
            Item {
                width: parent.width
                height: 40

                Item {
                    id: statusIcon
                    anchors.left: parent.left
                    anchors.leftMargin: 2
                    anchors.verticalCenter: parent.verticalCenter
                    width: 22
                    height: 22

                    IconText {
                        visible: Network.kind === "ethernet"
                        anchors.centerIn: parent
                        text: "lan"
                        font.pixelSize: 22
                        color: Network.connected ? Theme.accent : Qt.alpha(Theme.subtext, 0.7)
                    }

                    WifiIcon {
                        visible: Network.kind !== "ethernet"
                        anchors.centerIn: parent
                        size: 22
                        signalStrength: Network.signal
                        connected: Network.connected
                        radioEnabled: Network.wifiEnabled && Network.wifiHardwareEnabled
                        color: Network.connected ? Theme.accent : Theme.subtextSoft
                    }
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
                            if (Network.kind === "ethernet")
                                return "Ethernet";
                            if (Network.kind === "wifi")
                                return Network.ssid || "Wi-Fi";
                            return "Offline";
                        }
                        color: Theme.textSoft
                        font.family: Theme.mono
                        font.pixelSize: 14
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                        renderType: Text.NativeRendering
                    }

                    Text {
                        width: parent.width
                        text: {
                            if (Network.kind === "ethernet")
                                return Network.linkSpeed > 0 ? "Connected · " + Network.linkSpeed + " Mbps" : "Connected";

                            if (Network.kind === "wifi")
                                return "Connected · " + Network.signal + "%";

                            if (!Network.hasWifi)
                                return "No Wi-Fi adapter";
                            if (!Network.wifiHardwareEnabled)
                                return "Wi-Fi unavailable";
                            if (!Network.wifiEnabled)
                                return "Wi-Fi off";
                            return "Not connected";
                        }
                        color: Theme.subtextSoft
                        font.family: Theme.mono
                        font.pixelSize: 11
                        elide: Text.ElideRight
                        renderType: Text.NativeRendering
                    }
                }
            }

            // ── connected details ───────────────────────────────────
            Column {
                width: parent.width
                spacing: 3
                visible: Network.connected && win.detailRows.length > 0

                Repeater {
                    model: win.detailRows

                    delegate: Item {
                        id: detailRow
                        required property var modelData

                        width: parent.width
                        height: Math.max(15, detailValue.implicitHeight + 1)

                        Text {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.topMargin: 1
                            width: 86
                            text: modelData.label
                            color: Theme.subtextSoft
                            font.family: Theme.mono
                            font.pixelSize: 11
                            font.letterSpacing: 0.6
                            renderType: Text.NativeRendering
                        }

                        Text {
                            id: detailValue
                            anchors.left: parent.left
                            anchors.leftMargin: 94
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.topMargin: 1
                            text: modelData.value
                            color: Theme.textSoft
                            font.family: Theme.mono
                            font.pixelSize: 11
                            wrapMode: Text.NoWrap
                            renderType: Text.NativeRendering
                        }
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                visible: Network.hasWifi
                color: Qt.alpha(Theme.accent, 0.18)
            }

            // ── Wi-Fi radio toggle ──────────────────────────────────
            Item {
                width: parent.width
                height: 28
                visible: Network.hasWifi

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Wi-Fi"
                    color: Theme.textSoft
                    font.family: Theme.mono
                    font.pixelSize: 12
                    renderType: Text.NativeRendering
                }

                Text {
                    anchors.right: wifiSwitch.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: !Network.wifiHardwareEnabled ? "Unavailable" : (Network.wifiEnabled ? "On" : "Off")
                    color: Theme.subtextSoft
                    font.family: Theme.mono
                    font.pixelSize: 11
                    renderType: Text.NativeRendering
                }

                Rectangle {
                    id: wifiSwitch

                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 40
                    height: 20
                    radius: 10
                    color: Network.wifiEnabled ? Qt.alpha(Theme.accent, 0.22) : Theme.controlBgDisabled
                    border.width: 1
                    border.color: Network.wifiEnabled ? Qt.alpha(Theme.accent, 0.7) : Qt.alpha(Theme.accent, 0.15)
                    opacity: Network.wifiHardwareEnabled ? 1 : 0.45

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
                        x: Network.wifiEnabled ? parent.width - width - 3 : 3
                        color: Network.wifiEnabled ? Theme.accent : Theme.subtextSoft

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
                        enabled: Network.wifiHardwareEnabled
                        hoverEnabled: true
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: Network.toggleWifi()
                    }
                }
            }

            // ── status message when no list can be shown ────────────
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                visible: !Network.hasWifi || !Network.wifiEnabled || !Network.wifiHardwareEnabled
                topPadding: 4
                bottomPadding: 4
                text: !Network.hasWifi ? "No Wi-Fi adapter" : (!Network.wifiHardwareEnabled ? "Wi-Fi unavailable" : "Wi-Fi is off")
                color: Qt.alpha(Theme.subtext, 0.65)
                font.family: Theme.mono
                font.pixelSize: 11
                renderType: Text.NativeRendering
            }

            // ── available / saved tabs ──────────────────────────────
            Item {
                width: parent.width
                height: 28
                visible: Network.hasWifi && Network.wifiEnabled

                Row {
                    anchors.fill: parent
                    spacing: 4

                    Rectangle {
                        width: (parent.width - 4) / 2
                        height: parent.height
                        radius: 6
                        color: !win.savedOnly ? Qt.alpha(Theme.accent, 0.16) : (availableTabArea.containsMouse ? Theme.controlBgHover : Theme.controlBg)
                        border.width: 1
                        border.color: !win.savedOnly ? Qt.alpha(Theme.accent, 0.5) : Qt.alpha(Theme.accent, 0.14)

                        Text {
                            anchors.centerIn: parent
                            text: "Available"
                            color: !win.savedOnly ? Theme.accent : Theme.subtextSoft
                            font.family: Theme.mono
                            font.pixelSize: 11
                            renderType: Text.NativeRendering
                        }

                        MouseArea {
                            id: availableTabArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                win.savedOnly = false;
                                win.expandedName = "";
                                win.confirmForgetName = "";
                                win.actionError = "";
                            }
                        }
                    }

                    Rectangle {
                        width: (parent.width - 4) / 2
                        height: parent.height
                        radius: 6
                        color: win.savedOnly ? Qt.alpha(Theme.accent, 0.16) : (savedTabArea.containsMouse ? Theme.controlBgHover : Theme.controlBg)
                        border.width: 1
                        border.color: win.savedOnly ? Qt.alpha(Theme.accent, 0.5) : Qt.alpha(Theme.accent, 0.14)

                        Text {
                            anchors.centerIn: parent
                            text: win.savedCount > 0 ? "Saved (" + win.savedCount + ")" : "Saved"
                            color: win.savedOnly ? Theme.accent : Theme.subtextSoft
                            font.family: Theme.mono
                            font.pixelSize: 11
                            renderType: Text.NativeRendering
                        }

                        MouseArea {
                            id: savedTabArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                win.savedOnly = true;
                                win.expandedName = "";
                                win.confirmForgetName = "";
                                win.actionError = "";
                            }
                        }
                    }
                }
            }

            // ── list section label + rescan ─────────────────────────
            Item {
                width: parent.width
                height: 16
                visible: Network.hasWifi && Network.wifiEnabled

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: win.savedOnly ? "SAVED NETWORKS" : "AVAILABLE NETWORKS"
                    color: Theme.subtextSoft
                    font.family: Theme.mono
                    font.pixelSize: 10
                    font.letterSpacing: 1
                    renderType: Text.NativeRendering
                }

                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !win.savedOnly
                    text: Network.scanning ? "scanning…" : "rescan"
                    color: rescanArea.containsMouse ? Theme.accent : Theme.subtextSoft
                    font.family: Theme.mono
                    font.pixelSize: 11
                    renderType: Text.NativeRendering

                    MouseArea {
                        id: rescanArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Network.scan()
                    }
                }
            }

            // ── password prompt ─────────────────────────────────────
            Rectangle {
                width: parent.width
                height: visible ? passwordCol.implicitHeight + 16 : 0
                visible: win.passwordSsid !== ""
                clip: true
                radius: 8
                color: Theme.controlBg
                border.width: 1
                border.color: win.passwordError !== "" ? Qt.alpha(Theme.urgent, 0.7) : Qt.alpha(Theme.accent, 0.35)

                Column {
                    id: passwordCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 8
                    spacing: 6

                    Text {
                        width: parent.width
                        text: win.passwordError !== "" ? win.passwordError : "Password for " + win.passwordSsid
                        color: win.passwordError !== "" ? Theme.urgent : Theme.textSoft
                        font.family: Theme.mono
                        font.pixelSize: 11
                        elide: Text.ElideRight
                        renderType: Text.NativeRendering
                    }

                    Rectangle {
                        width: parent.width
                        height: 26
                        radius: 6
                        color: Qt.alpha(Theme.bg, .42)
                        border.width: 1
                        border.color: passwordInput.activeFocus ? Theme.accent : Qt.alpha(Theme.accent, 0.2)

                        TextInput {
                            id: passwordInput
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            verticalAlignment: TextInput.AlignVCenter
                            text: win.passwordText
                            echoMode: TextInput.Password
                            color: Theme.textSoft
                            selectionColor: Theme.accent
                            selectedTextColor: Theme.bg
                            font.family: Theme.mono
                            font.pixelSize: 12
                            font.letterSpacing: 2.0
                            clip: true
                            onTextChanged: win.passwordText = text

                            Keys.onPressed: function (event) {
                                if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                    win.submitPassword();
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_Escape) {
                                    win.cancelPassword();
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                                    win.leavePasswordFocus();
                                    event.accepted = true;
                                }
                            }
                        }

                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            visible: passwordInput.text === "" && !passwordInput.activeFocus
                            text: "Enter password"
                            color: Qt.alpha(Theme.subtext, 0.6)
                            font.family: Theme.mono
                            font.pixelSize: 11
                            renderType: Text.NativeRendering
                        }
                    }

                    Row {
                        width: parent.width
                        height: 24
                        spacing: 6

                        Rectangle {
                            width: (parent.width - 6) / 2
                            height: parent.height
                            radius: 6
                            color: connectPasswordArea.enabled && connectPasswordArea.containsMouse ? Qt.alpha(Theme.accent, 0.26) : (connectPasswordArea.enabled ? Qt.alpha(Theme.accent, 0.16) : Theme.controlBgDisabled)
                            border.width: 1
                            border.color: Qt.alpha(Theme.accent, connectPasswordArea.enabled ? 0.45 : 0.12)
                            opacity: connectPasswordArea.enabled ? 1 : 0.55

                            Text {
                                anchors.centerIn: parent
                                text: win.connecting ? "Connecting…" : "Connect"
                                color: Theme.accent
                                font.family: Theme.mono
                                font.pixelSize: 11
                                renderType: Text.NativeRendering
                            }

                            MouseArea {
                                id: connectPasswordArea
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: win.passwordText.length > 0 && !win.connecting
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: win.submitPassword()
                            }
                        }

                        Rectangle {
                            width: (parent.width - 6) / 2
                            height: parent.height
                            radius: 6
                            color: cancelPasswordArea.containsMouse ? Theme.controlBgHover : Theme.controlBg
                            border.width: 1
                            border.color: Qt.alpha(Theme.accent, 0.2)

                            Text {
                                anchors.centerIn: parent
                                text: "Cancel"
                                color: cancelPasswordArea.containsMouse ? Theme.accent : Theme.subtextSoft
                                font.family: Theme.mono
                                font.pixelSize: 11
                                renderType: Text.NativeRendering
                            }

                            MouseArea {
                                id: cancelPasswordArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.cancelPassword()
                            }
                        }
                    }
                }
            }

            // ── network list ────────────────────────────────────────
            Flickable {
                id: flick
                width: parent.width
                height: win.closing ? win.closeListHeight : ((Network.hasWifi && Network.wifiEnabled) ? Math.min(listCol.implicitHeight, win.listCap) : 0)
                visible: Network.hasWifi && Network.wifiEnabled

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
                        id: networkRepeater
                        model: win.shownNetworks

                        delegate: Rectangle {
                            id: row
                            required property var modelData
                            required property int index

                            readonly property var net: row.modelData
                            readonly property string ssid: net ? (net.name || "") : ""
                            readonly property bool connected: net ? net.connected === true : false
                            readonly property bool known: net ? net.known === true : false
                            readonly property bool selected: win.selectedIndex === row.index
                            readonly property bool expanded: win.expandedName === row.ssid
                            readonly property bool hovered: rowHover.hovered || headerArea.containsMouse
                            readonly property string stateText: {
                                if (!row.net)
                                    return "";
                                if (row.connected)
                                    return "Connected";
                                if (row.net.state === QNet.ConnectionState.Connecting)
                                    return "Connecting…";
                                if (row.net.state === QNet.ConnectionState.Disconnecting)
                                    return "Disconnecting…";
                                return "";
                            }

                            width: listCol.width
                            height: header.height + (row.expanded ? drawer.height + 8 : 0)
                            radius: 8
                            clip: true
                            color: row.connected ? Qt.alpha(Theme.accent, 0.10) : (row.selected ? Qt.alpha(Theme.accent, 0.12) : (row.hovered ? Theme.controlBgHover : Theme.controlBg))
                            border.width: 1
                            border.color: row.selected ? Qt.alpha(Theme.accent, 0.8) : (row.connected ? Qt.alpha(Theme.accent, 0.5) : (row.hovered || row.expanded ? Qt.alpha(Theme.accent, 0.4) : Qt.alpha(Theme.accent, 0.14)))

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

                            Item {
                                id: header
                                width: parent.width
                                height: 44

                                IconText {
                                    id: lockIcon
                                    anchors.left: parent.left
                                    anchors.leftMargin: 9
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: Network.needsPassword(row.net) ? "lock" : "lock_open"
                                    font.pixelSize: 15
                                    color: row.connected ? Theme.accent : Theme.subtextSoft
                                }

                                Column {
                                    anchors.left: lockIcon.right
                                    anchors.leftMargin: 8
                                    anchors.right: statusRow.left
                                    anchors.rightMargin: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 1

                                    Text {
                                        width: parent.width
                                        text: row.ssid || "Hidden network"
                                        color: row.connected ? Theme.accent : Theme.textSoft
                                        font.family: Theme.mono
                                        font.pixelSize: 13
                                        font.weight: row.connected ? Font.Medium : Font.Normal
                                        elide: Text.ElideRight
                                        renderType: Text.NativeRendering
                                    }

                                    Text {
                                        width: parent.width
                                        text: {
                                            if (!row.net)
                                                return "";
                                            if (row.connected)
                                                return "Connected · " + Network.securityLabel(row.net);
                                            if (row.stateText !== "")
                                                return row.stateText + " · " + Network.securityLabel(row.net);
                                            return Network.securityLabel(row.net);
                                        }
                                        color: Theme.subtextSoft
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
                                        visible: row.known && !row.connected
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "saved"
                                        color: Theme.subtextSoft
                                        font.family: Theme.mono
                                        font.pixelSize: 9
                                        renderType: Text.NativeRendering
                                    }

                                    Item {
                                        width: 18
                                        height: 11
                                        anchors.verticalCenter: parent.verticalCenter

                                        Row {
                                            anchors.bottom: parent.bottom
                                            spacing: 2

                                            Repeater {
                                                model: 4

                                                delegate: Rectangle {
                                                    required property int index

                                                    width: 3
                                                    height: 4 + index * 2
                                                    radius: 1
                                                    color: index < Network.signalBars(row.net) ? (row.connected ? Theme.accent : Theme.textSoft) : Qt.alpha(Theme.subtext, 0.25)

                                                    Behavior on color {
                                                        ColorAnimation {
                                                            duration: Theme.durHover
                                                        }
                                                    }
                                                }
                                            }
                                        }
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
                                        color: chevronArea.containsMouse || row.expanded ? Theme.controlBgHover : "transparent"
                                        border.width: 1
                                        border.color: chevronArea.containsMouse || row.expanded ? Qt.alpha(Theme.accent, 0.45) : "transparent"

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
                                        color: row.expanded || chevronArea.containsMouse ? Theme.accent : Theme.subtextSoft
                                    }

                                    MouseArea {
                                        id: chevronArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: win.toggleExpanded(row.net)
                                    }
                                }

                                MouseArea {
                                    id: headerArea
                                    anchors.left: parent.left
                                    anchors.right: chevron.left
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    hoverEnabled: true
                                    cursorShape: row.net && (row.net.state === QNet.ConnectionState.Connecting || row.net.state === QNet.ConnectionState.Disconnecting) ? Qt.BusyCursor : Qt.PointingHandCursor
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton

                                    onClicked: function (mouse) {
                                        if (mouse.button === Qt.RightButton)
                                            win.toggleExpanded(row.net);
                                        else
                                            win.connectNetwork(row.net);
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
                                color: Qt.alpha(Theme.bg, 0.42)
                                border.width: 1
                                border.color: Qt.alpha(Theme.accent, 0.22)
                                clip: true

                                Column {
                                    id: drawerCol
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.margins: 8
                                    spacing: 6

                                    Text {
                                        width: parent.width
                                        text: {
                                            var parts = [Network.securityLabel(row.net)];
                                            var pct = Network.signalPercent(row.net);
                                            if (pct > 0)
                                                parts.push("Signal " + pct + "%");
                                            if (row.known)
                                                parts.push("Saved profile");
                                            return parts.join(" · ");
                                        }
                                        color: Theme.subtextSoft
                                        font.family: Theme.mono
                                        font.pixelSize: 10
                                        wrapMode: Text.Wrap
                                        renderType: Text.NativeRendering
                                    }

                                    Item {
                                        id: passwordRow

                                        visible: row.known
                                        width: parent.width
                                        height: visible ? Math.max(22, passwordValue.implicitHeight + 2) : 0

                                        Text {
                                            id: passwordLabel
                                            anchors.left: parent.left
                                            anchors.top: parent.top
                                            anchors.topMargin: 3
                                            text: "Password"
                                            color: Theme.subtextSoft
                                            font.family: Theme.mono
                                            font.pixelSize: 10
                                            renderType: Text.NativeRendering
                                        }

                                        Text {
                                            id: passwordValue
                                            anchors.left: passwordLabel.right
                                            anchors.leftMargin: 8
                                            anchors.right: parent.right
                                            anchors.rightMargin: passwordToggle.visible ? 30 : 0
                                            anchors.top: parent.top
                                            anchors.topMargin: 2
                                            text: {
                                                if (!Network.needsPassword(row.net))
                                                    return "No password (open network)";
                                                if (win.savedPasswordSsid !== row.ssid)
                                                    return "••••••••";
                                                if (win.savedPasswordLoading)
                                                    return "Loading…";
                                                if (win.savedPasswordError !== "")
                                                    return win.savedPasswordError;
                                                return win.savedPasswordValue;
                                            }
                                            color: win.savedPasswordSsid === row.ssid && win.savedPasswordError !== "" ? Theme.urgent : (win.savedPasswordSsid === row.ssid && !win.savedPasswordLoading ? Theme.textSoft : Theme.subtextSoft)
                                            font.family: Theme.mono
                                            font.pixelSize: 11
                                            wrapMode: Text.WrapAnywhere
                                            renderType: Text.NativeRendering
                                        }

                                        Item {
                                            id: passwordToggle
                                            anchors.right: parent.right
                                            anchors.top: parent.top
                                            width: 24
                                            height: 22
                                            visible: row.known && Network.needsPassword(row.net)

                                            readonly property bool revealed: win.savedPasswordSsid === row.ssid

                                            Rectangle {
                                                anchors.fill: parent
                                                radius: 6
                                                color: passwordToggleArea.containsMouse ? Theme.controlBgHover : "transparent"
                                                border.width: 1
                                                border.color: passwordToggleArea.containsMouse ? Qt.alpha(Theme.accent, 0.45) : "transparent"

                                                Behavior on color {
                                                    ColorAnimation {
                                                        duration: Theme.durHover
                                                    }
                                                }
                                            }

                                            IconText {
                                                anchors.centerIn: parent
                                                text: passwordToggle.revealed ? "visibility_off" : "visibility"
                                                font.pixelSize: 15
                                                color: passwordToggleArea.containsMouse ? Theme.accent : Theme.subtextSoft

                                                Behavior on color {
                                                    ColorAnimation {
                                                        duration: Theme.durHover
                                                    }
                                                }
                                            }

                                            MouseArea {
                                                id: passwordToggleArea
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: win.toggleSavedPassword(row.net)
                                            }
                                        }
                                    }

                                    Row {
                                        width: parent.width
                                        height: 26
                                        spacing: 6

                                        Rectangle {
                                            readonly property bool focused: row.expanded && win.drawerButton === 0
                                            width: row.known ? (parent.width - 6) / 2 : parent.width
                                            height: parent.height
                                            radius: 6
                                            color: primaryActionArea.containsMouse && primaryActionArea.enabled ? Qt.alpha(Theme.accent, 0.26) : Qt.alpha(Theme.accent, focused ? 0.20 : 0.14)
                                            border.width: 1
                                            border.color: focused ? Qt.alpha(Theme.accent, 0.85) : Qt.alpha(Theme.accent, 0.45)
                                            opacity: primaryActionArea.enabled ? 1 : 0.55

                                            Text {
                                                anchors.centerIn: parent
                                                text: {
                                                    if (!row.net)
                                                        return "Connect";
                                                    if (row.net.state === QNet.ConnectionState.Connecting)
                                                        return "Connecting…";
                                                    if (row.connected)
                                                        return "Disconnect";
                                                    if (row.known)
                                                        return "Reconnect";
                                                    return "Connect";
                                                }
                                                color: Theme.accent
                                                font.family: Theme.mono
                                                font.pixelSize: 11
                                                renderType: Text.NativeRendering
                                            }

                                            MouseArea {
                                                id: primaryActionArea
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                enabled: row.net !== null && row.net.state !== QNet.ConnectionState.Connecting && row.net.state !== QNet.ConnectionState.Disconnecting
                                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                                onClicked: {
                                                    win.drawerButton = 0;
                                                    win.connectNetwork(row.net);
                                                }
                                            }
                                        }

                                        Rectangle {
                                            id: forgetButton
                                            readonly property bool focused: row.expanded && win.drawerButton === 1
                                            visible: row.known
                                            width: visible ? (parent.width - 6) / 2 : 0
                                            height: parent.height
                                            radius: 6
                                            color: forgetArea.containsMouse ? Qt.alpha(Theme.urgent, 0.22) : Qt.alpha(Theme.urgent, .1)
                                            border.width: 1
                                            border.color: win.confirmForgetName === row.ssid ? Qt.alpha(Theme.urgent, 0.7) : (forgetButton.focused ? Qt.alpha(Theme.urgent, 0.85) : Qt.alpha(Theme.urgent, 0.2))

                                            Text {
                                                anchors.centerIn: parent
                                                text: win.confirmForgetName === row.ssid ? "Confirm" : "Forget"
                                                color: (forgetArea.containsMouse || forgetButton.focused) ? Theme.urgent : Theme.textSoft
                                                font.family: Theme.mono
                                                font.pixelSize: 11
                                                renderType: Text.NativeRendering
                                            }

                                            MouseArea {
                                                id: forgetArea
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: win.requestForget(row.net)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        visible: win.shownNetworks.length === 0
                        width: listCol.width
                        horizontalAlignment: Text.AlignHCenter
                        topPadding: 8
                        bottomPadding: 8
                        text: win.savedOnly ? "No saved networks" : (Network.scanning ? "Scanning…" : "No networks found")
                        color: Qt.alpha(Theme.subtext, 0.65)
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
                text: "tab tabs · jk move · enter open · r rescan · o wifi · esc"
                color: Qt.alpha(Theme.subtext, 0.55)
                font.family: Theme.mono
                font.pixelSize: 9
                elide: Text.ElideRight
                renderType: Text.NativeRendering
            }
        }
    }
}
