import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components
import qs.theme

PanelWindow {
    id: win

    property var barWindow: null
    property real anchorX: 0
    property bool open: false
    property bool centered: false
    property string confirmAction: ""
    property int focusIndex: 0

    readonly property real barOffsetX: win.barWindow ? (win.width - win.barWindow.width) / 2 : 0
    readonly property real barOffsetY: win.barWindow ? win.barWindow.margins.top : 12
    readonly property real barBottom: win.barOffsetY + (win.barWindow ? win.barWindow.height : 36)
    readonly property int panelWidth: 360
    property real reveal: win.open ? 1 : 0

    readonly property var actionTiles: [
        {
            id: "lock",
            icon: "lock",
            label: "Lock",
            desc: "Lock screen"
        },
        {
            id: "logout",
            icon: "logout",
            label: "Log Out",
            desc: "End session"
        },
        {
            id: "suspend",
            icon: "bedtime",
            label: "Suspend",
            desc: "Sleep system"
        },
        {
            id: "restart",
            icon: "restart_alt",
            label: "Restart",
            desc: "Reboot PC"
        }
    ]

    readonly property string subtitle: {
        var user = Session.userName;
        var host = Perf.hostName;
        if (user.length > 0 && host.length > 0)
            return user + " @ " + host;
        return user || host || "Session";
    }

    function cancelConfirm() {
        win.confirmAction = "";
    }

    function actionCount() {
        return win.actionTiles.length + 1;
    }

    function actionKindAt(index) {
        var i = ((index % win.actionCount()) + win.actionCount()) % win.actionCount();
        if (i < win.actionTiles.length)
            return win.actionTiles[i].id;
        return "shutdown";
    }

    function indexOfAction(kind) {
        for (var i = 0; i < win.actionTiles.length; i++) {
            if (win.actionTiles[i].id === kind)
                return i;
        }
        return kind === "shutdown" ? win.actionTiles.length : 0;
    }

    function moveFocus(delta) {
        var count = win.actionCount();
        var i = win.focusIndex;

        // Xuống (delta = 2)
        if (delta === 2) {
            if (i === 0) {
                win.focusIndex = 2;
                return;
            }  // lock → suspend
            if (i === 1) {
                win.focusIndex = 3;
                return;
            }  // logout → restart
            if (i === 2) {
                win.focusIndex = 4;
                return;
            }  // suspend → shutdown
            if (i === 3) {
                win.focusIndex = 4;
                return;
            }  // restart → shutdown
            if (i === 4) {
                win.focusIndex = 0;
                return;
            }  // shutdown → lock (vòng lại)
        }

        // Lên (delta = -2)
        if (delta === -2) {
            if (i === 0) {
                win.focusIndex = 4;
                return;
            }  // lock → shutdown
            if (i === 1) {
                win.focusIndex = 4;
                return;
            }  // logout → shutdown
            if (i === 2) {
                win.focusIndex = 0;
                return;
            }  // suspend → lock
            if (i === 3) {
                win.focusIndex = 1;
                return;
            }  // restart → logout
            if (i === 4) {
                win.focusIndex = 2;
                return;
            }  // shutdown → suspend
        }

        win.focusIndex = ((i + delta) % count + count) % count;
    }

    function activateFocus() {
        win.handleAction(win.actionKindAt(win.focusIndex));
    }

    function close() {
        win.cancelConfirm();
        if (win.open)
            win.open = false;
    }

    function handleKey(event) {
        var key = event.key;

        if (key === Qt.Key_Escape) {
            if (win.confirmAction !== "")
                win.cancelConfirm();
            else
                win.close();
            return true;
        }

        if (key === Qt.Key_Tab || key === Qt.Key_Backtab) {
            win.moveFocus((key === Qt.Key_Backtab) ? -1 : 1);
            return true;
        }
        if (key === Qt.Key_Down || key === Qt.Key_J) {
            win.moveFocus(2);
            return true;
        }
        if (key === Qt.Key_Up || key === Qt.Key_K) {
            win.moveFocus(-2);
            return true;
        }
        if (key === Qt.Key_Left || key === Qt.Key_H) {
            win.moveFocus(-1);
            return true;
        }
        if (key === Qt.Key_Right || key === Qt.Key_L) {
            win.moveFocus(1);
            return true;
        }
        if (key === Qt.Key_Return || key === Qt.Key_Enter) {
            win.activateFocus();
            return true;
        }

        if (key === Qt.Key_O)
            win.handleAction("lock");
        else if (key === Qt.Key_Q)
            win.handleAction("logout");
        else if (key === Qt.Key_R)
            win.handleAction("restart");
        else if (key === Qt.Key_S)
            win.handleAction("shutdown");
        else if (key === Qt.Key_D)
            win.handleAction("suspend");
        else
            return false;
        return true;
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

        Session.clearError();
        win.cancelConfirm();
        win.open = true;
    }

    function handleAction(kind) {
        if (Session.busy)
            return;

        win.focusIndex = win.indexOfAction(kind);

        if (win.confirmAction === kind) {
            win.confirmAction = "";
            if (kind === "lock") {
                win.close();
                Lock.lock();
                return;
            }
            if (Session.runAction(kind))
                win.close();
            return;
        }

        win.confirmAction = kind;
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
    WlrLayershell.namespace: "nshell-logout-panel"

    onOpenChanged: {
        if (win.open) {
            win.focusIndex = 0;
            card.forceActiveFocus();
        } else {
            win.cancelConfirm();
        }
    }

    onConfirmActionChanged: {
        if (win.confirmAction !== "")
            confirmTimer.restart();
        else
            confirmTimer.stop();
    }

    Behavior on reveal {
        NumberAnimation {
            duration: win.open ? Theme.durPanelOpen : Theme.durPanelClose
            easing.type: Theme.easeOut
        }
    }

    Timer {
        id: confirmTimer
        interval: 3000
        repeat: false
        onTriggered: win.confirmAction = ""
    }

    MouseArea {
        anchors.fill: parent
        onClicked: win.close()
    }

    Rectangle {
        id: card

        width: win.panelWidth
        height: win.centered ? Math.min(win.height - 48, col.implicitHeight + 24) : Math.min(win.height - win.barBottom - 24, col.implicitHeight + 24)
        radius: 10

        Behavior on width {
            NumberAnimation {
                duration: Theme.anim
                easing.type: Theme.easeOut
            }
        }

        Behavior on height {
            NumberAnimation {
                duration: Theme.anim
                easing.type: Theme.easeOut
            }
        }
        color: Qt.alpha(Theme.bg, .5)
        border.width: 1
        border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)
        opacity: win.reveal
        focus: win.open
        clip: true

        x: win.centered ? Math.round((win.width - width) / 2) : Math.round(Math.max(6, Math.min(win.width - width - 6, win.barOffsetX + win.anchorX - width / 2)))
        y: win.centered ? Math.round((win.height - height) / 2) : Math.round(win.barBottom + 8 + 4 * (1 - win.reveal))

        Keys.onPressed: function (event) {
            if (win.handleKey(event))
                event.accepted = true;
        }

        // Subtle accent wash at the top of the card.
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 84
            radius: parent.radius
            gradient: Gradient {
                GradientStop {
                    position: 0.0
                    color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.10)
                }
                GradientStop {
                    position: 1.0
                    color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.0)
                }
            }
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
            spacing: 10

            // ── header ──────────────────────────────────────────────
            Item {
                width: parent.width
                height: 42

                Rectangle {
                    id: headerWell
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: 40
                    height: 40
                    radius: 11
                    color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)
                    border.width: 1
                    border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.30)

                    IconText {
                        anchors.centerIn: parent
                        text: "power_settings_new"
                        font.pixelSize: 22
                        fill: 1
                        color: Theme.accent
                    }
                }

                Column {
                    anchors.left: headerWell.right
                    anchors.leftMargin: 10
                    anchors.right: closeBox.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    Text {
                        width: parent.width
                        text: "Session"
                        color: Theme.text
                        font.family: Theme.mono
                        font.pixelSize: 15
                        font.letterSpacing: 1.4
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                        renderType: Text.NativeRendering
                    }

                    Text {
                        width: parent.width
                        text: win.subtitle
                        color: Theme.subtext
                        font.family: Theme.mono
                        font.pixelSize: 10
                        elide: Text.ElideRight
                        renderType: Text.NativeRendering
                    }
                }

                Item {
                    id: closeBox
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

            // ── status pills ────────────────────────────────────────
            Row {
                width: parent.width
                spacing: 6

                Rectangle {
                    visible: Battery.present
                    height: 24
                    width: battPill.implicitWidth + 18
                    radius: 6
                    color: Qt.alpha(Theme.surfaceHigh, 0.42)
                    border.width: 1
                    border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)

                    Row {
                        id: battPill
                        anchors.centerIn: parent
                        spacing: 5

                        IconText {
                            text: Battery.charging ? "battery_charging_full" : (Battery.low ? "battery_alert" : "battery_full")
                            font.pixelSize: 13
                            color: Battery.low ? Theme.urgent : Theme.accent
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: Battery.pct + "% · " + Battery.stateLabel
                            color: Theme.subtext
                            font.family: Theme.mono
                            font.pixelSize: 10
                            renderType: Text.NativeRendering
                        }
                    }
                }

                Rectangle {
                    height: 24
                    width: powerPill.implicitWidth + 18
                    radius: 6
                    color: Qt.alpha(Theme.surfaceHigh, 0.42)
                    border.width: 1
                    border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)

                    Row {
                        id: powerPill
                        anchors.centerIn: parent
                        spacing: 5

                        IconText {
                            text: Power.icon
                            font.pixelSize: 13
                            color: Theme.accent
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: Power.profileLabel
                            color: Theme.subtext
                            font.family: Theme.mono
                            font.pixelSize: 10
                            renderType: Text.NativeRendering
                        }
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
            }

            // ── action grid ─────────────────────────────────────────
            Grid {
                id: grid
                width: parent.width
                columns: 2
                spacing: 8
                readonly property int rows: Math.ceil(win.actionTiles.length / columns)
                height: rows * 64 + Math.max(0, rows - 1) * spacing

                Repeater {
                    model: win.actionTiles

                    delegate: Rectangle {
                        id: tile
                        required property var modelData
                        required property int index

                        readonly property bool placeholder: tile.modelData.placeholder === true
                        readonly property bool confirming: win.confirmAction === tile.modelData.id
                        readonly property bool focused: win.focusIndex === tile.index && !tile.placeholder
                        readonly property bool hovered: (tileMouse.containsMouse || tile.focused) && !tile.placeholder && !Session.busy

                        width: (grid.width - grid.spacing) / 2
                        height: 64
                        radius: 9
                        opacity: tile.placeholder ? 0.55 : 1
                        scale: (tileMouse.pressed && !tile.placeholder) ? 0.98 : 1

                        color: tile.confirming ? Qt.rgba(Theme.urgent.r, Theme.urgent.g, Theme.urgent.b, 0.16) : (tile.hovered ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14) : Qt.alpha(Theme.surfaceHigh, 0.38))
                        border.width: 1
                        border.color: tile.confirming ? Qt.rgba(Theme.urgent.r, Theme.urgent.g, Theme.urgent.b, 0.78) : (tile.focused ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.8) : (tile.hovered ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.45) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.15)))

                        Behavior on color {
                            ColorAnimation {
                                duration: Theme.durHover
                            }
                        }

                        Behavior on border.color {
                            ColorAnimation {
                                duration: Theme.durHover
                            }
                        }

                        Behavior on scale {
                            NumberAnimation {
                                duration: 90
                                easing.type: Easing.OutCubic
                            }
                        }

                        Row {
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            anchors.right: parent.right
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 9

                            Rectangle {
                                width: 30
                                height: 30
                                radius: 8
                                anchors.verticalCenter: parent.verticalCenter
                                color: tile.confirming ? Qt.rgba(Theme.urgent.r, Theme.urgent.g, Theme.urgent.b, 0.20) : (tile.hovered ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16) : Qt.alpha(Theme.surfaceBright, 0.50))

                                IconText {
                                    anchors.centerIn: parent
                                    text: tile.modelData.icon
                                    font.pixelSize: 17
                                    fill: 0
                                    color: tile.confirming ? Theme.urgent : (tile.hovered ? Theme.accent : Theme.subtext)
                                }
                            }

                            Column {
                                width: parent.width - 39
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 1

                                Text {
                                    width: parent.width
                                    text: tile.confirming ? "Confirm?" : tile.modelData.label
                                    color: tile.confirming ? Theme.urgent : (tile.hovered ? Theme.accent : Theme.text)
                                    font.family: Theme.mono
                                    font.pixelSize: 13
                                    font.weight: Font.Medium
                                    elide: Text.ElideRight
                                    renderType: Text.NativeRendering
                                }

                                Text {
                                    width: parent.width
                                    text: tile.confirming ? "Click again" : tile.modelData.desc
                                    color: tile.confirming ? Qt.rgba(Theme.urgent.r, Theme.urgent.g, Theme.urgent.b, 0.85) : Theme.subtext
                                    font.family: Theme.mono
                                    font.pixelSize: 10
                                    elide: Text.ElideRight
                                    renderType: Text.NativeRendering
                                }
                            }
                        }

                        MouseArea {
                            id: tileMouse
                            anchors.fill: parent
                            enabled: !tile.placeholder && !Session.busy
                            hoverEnabled: true
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: win.handleAction(tile.modelData.id)
                        }
                    }
                }
            }

            // ── shutdown ────────────────────────────────────────────
            Rectangle {
                id: shutdownTile

                readonly property bool confirming: win.confirmAction === "shutdown"
                readonly property bool focused: win.focusIndex === win.actionTiles.length && !Session.busy
                readonly property bool hovered: (shutdownMouse.containsMouse || focused) && !Session.busy

                width: parent.width
                height: 54
                radius: 9
                scale: shutdownMouse.pressed ? 0.98 : 1
                color: shutdownTile.confirming ? Qt.rgba(Theme.urgent.r, Theme.urgent.g, Theme.urgent.b, 0.24) : (shutdownTile.hovered ? Qt.rgba(Theme.urgent.r, Theme.urgent.g, Theme.urgent.b, 0.14) : Qt.rgba(Theme.urgent.r, Theme.urgent.g, Theme.urgent.b, 0.06))
                border.width: 1
                border.color: shutdownTile.confirming ? Theme.urgent : (shutdownTile.focused ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.8) : (shutdownTile.hovered ? Qt.rgba(Theme.urgent.r, Theme.urgent.g, Theme.urgent.b, 0.58) : Qt.rgba(Theme.urgent.r, Theme.urgent.g, Theme.urgent.b, 0.24)))

                Behavior on color {
                    ColorAnimation {
                        duration: Theme.durHover
                    }
                }

                Behavior on border.color {
                    ColorAnimation {
                        duration: Theme.durHover
                    }
                }

                Behavior on scale {
                    NumberAnimation {
                        duration: 90
                        easing.type: Easing.OutCubic
                    }
                }

                Row {
                    anchors.left: parent.left
                    anchors.leftMargin: 11
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10

                    Rectangle {
                        width: 30
                        height: 30
                        radius: 8
                        anchors.verticalCenter: parent.verticalCenter
                        color: Qt.rgba(Theme.urgent.r, Theme.urgent.g, Theme.urgent.b, shutdownTile.confirming ? 0.26 : 0.14)

                        IconText {
                            anchors.centerIn: parent
                            text: "power_settings_new"
                            font.pixelSize: 17
                            fill: 1
                            color: Theme.urgent
                        }
                    }

                    Column {
                        width: parent.width - 40
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            width: parent.width
                            text: shutdownTile.confirming ? "Confirm Shutdown?" : "Shut Down"
                            color: (shutdownTile.confirming || shutdownTile.hovered) ? Theme.urgent : Theme.text
                            font.family: Theme.mono
                            font.pixelSize: 13
                            font.weight: Font.Medium
                            elide: Text.ElideRight
                            renderType: Text.NativeRendering
                        }

                        Text {
                            width: parent.width
                            text: shutdownTile.confirming ? "Click again to power off" : "Power off system"
                            color: shutdownTile.confirming ? Qt.rgba(Theme.urgent.r, Theme.urgent.g, Theme.urgent.b, 0.85) : Theme.subtext
                            font.family: Theme.mono
                            font.pixelSize: 10
                            elide: Text.ElideRight
                            renderType: Text.NativeRendering
                        }
                    }
                }

                MouseArea {
                    id: shutdownMouse
                    anchors.fill: parent
                    enabled: !Session.busy
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: win.handleAction("shutdown")
                }
            }

            // ── error (if an action failed) ─────────────────────────
            Text {
                visible: Session.lastError.length > 0
                width: parent.width
                text: Session.lastError
                color: Theme.urgent
                font.family: Theme.mono
                font.pixelSize: 10
                wrapMode: Text.Wrap
                renderType: Text.NativeRendering
            }

            // ── shortcuts ───────────────────────────────────────────
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignLeft
                text: "q logout · o lock · r restart · d suspend · s shutdown · press twice"
                color: Qt.rgba(Theme.subtext.r, Theme.subtext.g, Theme.subtext.b, 0.6)
                font.family: Theme.mono
                font.pixelSize: 9
                elide: Text.ElideRight
                renderType: Text.NativeRendering
            }
        }
    }
}
