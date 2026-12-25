import QtQuick
import Quickshell
import qs.services
import qs.components
import qs.theme

Item {
    id: root

    property bool entered: false
    property bool showPassword: false
    property string confirmAction: ""

    readonly property real uiScale: Math.max(0.74, Math.min(1.2, Math.min(width / 1920, height / 1080)))
    readonly property color urgentSoft: Qt.rgba(Theme.urgent.r, Theme.urgent.g, Theme.urgent.b, 0.12)
    readonly property color accentSoft: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)

    readonly property string timeText: {
        var d = clock.date;
        var h = d.getHours();
        var m = d.getMinutes();
        return (h < 10 ? "0" + h : h) + ":" + (m < 10 ? "0" + m : m);
    }

    readonly property string dateText: {
        var d = clock.date;
        var days = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];
        var months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
        return (days[d.getDay()] + ", " + d.getDate() + " " + months[d.getMonth()] + " " + d.getFullYear()).toUpperCase();
    }

    readonly property string subtitle: {
        var user = Session.userName;
        var host = Perf.hostName;
        if (user.length > 0 && host.length > 0)
            return user + " @ " + host;
        return user || host || "Session";
    }

    readonly property string initial: Session.userName.length > 0 ? Session.userName.charAt(0).toUpperCase() : "?"

    readonly property string networkLabel: {
        if (!Network.connected)
            return Network.hasWifi ? "Offline" : "No network";
        if (Network.kind === "wifi")
            return Network.ssid.length > 0 ? Network.ssid : "Wi-Fi";
        return "Ethernet";
    }

    readonly property string batteryLabel: Battery.present ? Battery.pct + "% · " + Battery.stateLabel : ""

    readonly property var powerActions: [
        {
            id: "suspend",
            icon: "bedtime",
            label: "Suspend"
        },
        {
            id: "restart",
            icon: "restart_alt",
            label: "Restart"
        },
        {
            id: "shutdown",
            icon: "power_settings_new",
            label: "Shut Down"
        }
    ]

    function focusPassword() {
        if (!Lock.success)
            passwordInput.forceActiveFocus();
    }

    function submitPassword() {
        if (Lock.authenticating || Lock.success)
            return;
        var pw = passwordInput.text;
        passwordInput.text = "";
        root.showPassword = false;
        Lock.submit(pw);
        passwordInput.forceActiveFocus();
    }

    function handleAction(kind) {
        if (Session.busy)
            return;
        if (root.confirmAction === kind) {
            root.confirmAction = "";
            Session.runAction(kind);
            return;
        }
        root.confirmAction = kind;
    }

    function openState() {
        return root.entered && !Lock.success;
    }

    Component.onCompleted: {
        Session.clearError();
        root.entered = true;
        Qt.callLater(function () {
            root.focusPassword();
        });
    }

    onConfirmActionChanged: {
        if (root.confirmAction !== "")
            actionConfirmTimer.restart();
        else
            actionConfirmTimer.stop();
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Connections {
        target: Lock
        function onAuthenticatingChanged() {
            if (!Lock.authenticating && Lock.locked && !Lock.success)
                Qt.callLater(function () {
                    root.focusPassword();
                });
        }
        function onSuccessChanged() {
            if (Lock.success)
                root.confirmAction = "";
        }
        function onErrorNonceChanged() {
            if (Lock.error.length > 0)
                shakeAnim.restart();
        }
    }

    // ── backdrop ────────────────────────────────────────────────────────
    Rectangle {
        anchors.fill: parent
        color: Theme.bg
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop {
                position: 0.0
                color: Theme.surfaceLow
            }
            GradientStop {
                position: 1.0
                color: Theme.bg
            }
        }
    }

    Image {
        id: wall
        anchors.fill: parent
        source: Wallpaper.currentPath.length > 0 ? Wallpaper.fileUrl(Wallpaper.currentPath) : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
        sourceSize: Qt.size(Math.max(1, Math.round(root.width)), Math.max(1, Math.round(root.height)))
        opacity: status === Image.Ready ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: 260
                easing.type: Easing.OutCubic
            }
        }
    }

    Rectangle {
        id: dim
        anchors.fill: parent
        opacity: Lock.success ? 0 : 1
        gradient: Gradient {
            GradientStop {
                position: 0.0
                color: Qt.alpha(Theme.bg, 0.38)
            }
            GradientStop {
                position: 0.48
                color: Qt.alpha(Theme.bg, 0.28)
            }
            GradientStop {
                position: 1.0
                color: Qt.alpha(Theme.bg, 0.80)
            }
        }

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.durPanel
                easing.type: Easing.OutCubic
            }
        }
    }

    Rectangle {
        id: accentWash
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: Math.round(parent.height * 0.56)
        opacity: Lock.success ? 0 : 1
        gradient: Gradient {
            GradientStop {
                position: 0.0
                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)
            }
            GradientStop {
                position: 0.55
                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.03)
            }
            GradientStop {
                position: 1.0
                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.0)
            }
        }

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.durPanel
                easing.type: Easing.OutCubic
            }
        }
    }

    // Clicking anywhere keeps keyboard focus on the password field.
    MouseArea {
        anchors.fill: parent
        onClicked: {
            root.confirmAction = "";
            root.focusPassword();
        }
    }

    // ── foreground ──────────────────────────────────────────────────────
    Item {
        id: stage
        anchors.fill: parent
        opacity: root.openState() ? 1 : 0
        visible: opacity > 0.001

        Behavior on opacity {
            NumberAnimation {
                duration: Lock.success ? Theme.durPanel : 240
                easing.type: Easing.OutCubic
            }
        }

        // Big clock + date.
        Column {
            id: clockBlock
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round(root.height * 0.115) + (root.entered ? 0 : Math.round(10 * root.uiScale))

            Behavior on y {
                NumberAnimation {
                    duration: 240
                    easing.type: Easing.OutCubic
                }
            }

            spacing: Math.round(2 * root.uiScale)

            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: timeLabel.implicitWidth
                height: timeLabel.implicitHeight

                Text {
                    x: 1
                    y: Math.round(2 * root.uiScale)
                    text: root.timeText
                    color: Qt.alpha(Theme.bg, 0.55)
                    font.family: Theme.mono
                    font.pixelSize: Math.round(112 * root.uiScale)
                    font.weight: Font.Medium
                    font.letterSpacing: -2
                    font.features: ({
                            "tnum": 1
                        })
                    renderType: Text.NativeRendering
                }

                Text {
                    id: timeLabel
                    text: root.timeText
                    color: Theme.text
                    font.family: Theme.mono
                    font.pixelSize: Math.round(112 * root.uiScale)
                    font.weight: Font.Medium
                    font.letterSpacing: -2
                    font.features: ({
                            "tnum": 1
                        })
                    renderType: Text.NativeRendering
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.dateText
                color: Qt.rgba(Theme.subtext.r, Theme.subtext.g, Theme.subtext.b, 0.92)
                font.family: Theme.mono
                font.pixelSize: Math.round(13 * root.uiScale)
                font.letterSpacing: 1.8
                renderType: Text.NativeRendering
            }
        }

        // Auth card.
        Rectangle {
            id: card

            readonly property int pad: Math.round(24 * root.uiScale)

            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.max(clockBlock.y + clockBlock.height + Math.round(64 * root.uiScale), Math.round(root.height * 0.50))
            width: Math.min(Math.round(440 * root.uiScale), root.width - 48)
            height: cardCol.implicitHeight + pad * 2
            radius: Math.round(18 * root.uiScale)
            color: Qt.alpha(Theme.bg, .5)
            border.width: 1
            border.color: Lock.error.length > 0 ? Qt.rgba(Theme.urgent.r, Theme.urgent.g, Theme.urgent.b, 0.58) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)
            clip: true

            Behavior on border.color {
                ColorAnimation {
                    duration: Theme.durHover
                }
            }

            transform: Translate {
                id: cardShake
            }

            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: Math.round(110 * root.uiScale)
                radius: card.radius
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

            Column {
                id: cardCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: card.pad
                spacing: Math.round(18 * root.uiScale)

                // Header: avatar + session label.
                Row {
                    width: parent.width
                    height: Math.round(64 * root.uiScale)
                    spacing: Math.round(14 * root.uiScale)

                    Item {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.round(64 * root.uiScale)
                        height: width

                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.07)
                            border.width: 1
                            border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.26)
                        }

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: Math.round(5 * root.uiScale)
                            radius: width / 2
                            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.15)
                            border.width: 1
                            border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.34)

                            Text {
                                anchors.centerIn: parent
                                text: root.initial
                                color: Theme.accent
                                font.family: Theme.mono
                                font.pixelSize: Math.round(24 * root.uiScale)
                                font.weight: Font.Medium
                                renderType: Text.NativeRendering
                            }
                        }
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - Math.round(64 * root.uiScale) - parent.spacing
                        spacing: Math.round(3 * root.uiScale)

                        Text {
                            width: parent.width
                            text: "Unlock session"
                            color: Theme.text
                            font.family: Theme.mono
                            font.pixelSize: Math.round(16 * root.uiScale)
                            font.weight: Font.Medium
                            font.letterSpacing: 0.5
                            elide: Text.ElideRight
                            renderType: Text.NativeRendering
                        }

                        Text {
                            width: parent.width
                            text: root.subtitle
                            color: Theme.subtext
                            font.family: Theme.mono
                            font.pixelSize: Math.round(10.5 * root.uiScale)
                            elide: Text.ElideRight
                            renderType: Text.NativeRendering
                        }
                    }
                }

                // Password field.
                Item {
                    width: parent.width
                    height: Math.round(52 * root.uiScale)

                    Rectangle {
                        anchors.fill: parent
                        radius: Math.round(12 * root.uiScale)
                        color: Qt.alpha(Theme.surfaceHigh, 0.48)
                        border.width: 1
                        border.color: Lock.error.length > 0 ? Qt.rgba(Theme.urgent.r, Theme.urgent.g, Theme.urgent.b, 0.72) : (passwordInput.activeFocus ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.62) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18))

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
                    }

                    IconText {
                        id: lockIcon
                        anchors.left: parent.left
                        anchors.leftMargin: Math.round(14 * root.uiScale)
                        anchors.verticalCenter: parent.verticalCenter
                        text: "lock"
                        font.pixelSize: Math.round(17 * root.uiScale)
                        color: Lock.error.length > 0 ? Theme.urgent : (passwordInput.activeFocus ? Theme.accent : Theme.subtext)

                        Behavior on color {
                            ColorAnimation {
                                duration: Theme.durHover
                            }
                        }
                    }

                    Text {
                        anchors.left: passwordInput.left
                        anchors.verticalCenter: passwordInput.verticalCenter
                        visible: passwordInput.text.length === 0
                        text: Lock.authenticating ? "Verifying…" : "Enter password"
                        color: Qt.rgba(Theme.subtext.r, Theme.subtext.g, Theme.subtext.b, 0.68)
                        font.family: Theme.mono
                        font.pixelSize: Math.round(13.5 * root.uiScale)
                        renderType: Text.NativeRendering
                    }

                    TextInput {
                        id: passwordInput
                        anchors.left: lockIcon.right
                        anchors.leftMargin: Math.round(10 * root.uiScale)
                        anchors.right: eyeWrap.left
                        anchors.rightMargin: Math.round(4 * root.uiScale)
                        anchors.verticalCenter: parent.verticalCenter
                        height: Math.round(30 * root.uiScale)
                        color: Theme.text
                        selectionColor: Theme.accent
                        selectedTextColor: Theme.bg
                        font.family: Theme.mono
                        font.pixelSize: Math.round(14 * root.uiScale)
                        font.letterSpacing: 1.2
                        renderType: Text.NativeRendering
                        echoMode: root.showPassword ? TextInput.Normal : TextInput.Password
                        passwordCharacter: "•"
                        clip: true
                        selectByMouse: true
                        verticalAlignment: TextInput.AlignVCenter
                        readOnly: Lock.authenticating || Lock.success

                        onAccepted: root.submitPassword()
                        onTextEdited: Lock.clearError()

                        Keys.onPressed: function (event) {
                            if (event.key === Qt.Key_Escape) {
                                passwordInput.text = "";
                                Lock.clearError();
                                event.accepted = true;
                            }
                        }
                    }

                    Item {
                        id: eyeWrap
                        anchors.right: submitWrap.left
                        anchors.rightMargin: Math.round(4 * root.uiScale)
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.round(30 * root.uiScale)
                        height: width
                        visible: passwordInput.text.length > 0 && !Lock.authenticating && !Lock.success

                        IconText {
                            anchors.centerIn: parent
                            text: root.showPassword ? "visibility_off" : "visibility"
                            font.pixelSize: Math.round(16 * root.uiScale)
                            color: eyeMouse.containsMouse ? Theme.accent : Theme.subtext

                            Behavior on color {
                                ColorAnimation {
                                    duration: Theme.durHover
                                }
                            }
                        }

                        MouseArea {
                            id: eyeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.showPassword = !root.showPassword;
                                passwordInput.forceActiveFocus();
                            }
                        }
                    }

                    Item {
                        id: submitWrap
                        anchors.right: parent.right
                        anchors.rightMargin: Math.round(7 * root.uiScale)
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.round(38 * root.uiScale)
                        height: width

                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                            color: Lock.authenticating ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14) : (submitMouse.pressed ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.78) : (submitMouse.containsMouse ? Qt.lighter(Theme.accent, 1.08) : Theme.accent))

                            Behavior on color {
                                ColorAnimation {
                                    duration: Theme.durHover
                                }
                            }

                            IconText {
                                anchors.centerIn: parent
                                visible: !Lock.authenticating
                                text: "arrow_forward"
                                fill: 1
                                font.pixelSize: Math.round(18 * root.uiScale)
                                color: Theme.onAccent
                            }

                            Item {
                                id: spinnerWrap
                                anchors.centerIn: parent
                                width: Math.round(20 * root.uiScale)
                                height: width
                                visible: Lock.authenticating

                                IconText {
                                    anchors.centerIn: parent
                                    text: "progress_activity"
                                    font.pixelSize: Math.round(18 * root.uiScale)
                                    color: Theme.accent
                                }

                                NumberAnimation {
                                    target: spinnerWrap
                                    property: "rotation"
                                    from: 0
                                    to: 360
                                    duration: 900
                                    loops: Animation.Infinite
                                    running: Lock.authenticating
                                }
                            }
                        }

                        MouseArea {
                            id: submitMouse
                            anchors.fill: parent
                            enabled: !Lock.authenticating && !Lock.success
                            hoverEnabled: true
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: root.submitPassword()
                        }
                    }
                }

                // Hint / error / caps lock.
                Item {
                    width: parent.width
                    height: Math.round(20 * root.uiScale)

                    Text {
                        anchors.left: parent.left
                        anchors.right: capsChip.visible ? capsChip.left : parent.right
                        anchors.rightMargin: Math.round(8 * root.uiScale)
                        anchors.verticalCenter: parent.verticalCenter
                        text: Lock.error.length > 0 ? Lock.error : (Lock.authenticating ? "Verifying password…" : "Press Enter to unlock")
                        color: Lock.error.length > 0 ? Theme.urgent : Theme.subtext
                        font.family: Theme.mono
                        font.pixelSize: Math.round(10.5 * root.uiScale)
                        font.weight: Lock.error.length > 0 ? Font.Medium : Font.Normal
                        elide: Text.ElideRight
                        renderType: Text.NativeRendering

                        Behavior on color {
                            ColorAnimation {
                                duration: Theme.durHover
                            }
                        }
                    }

                    Rectangle {
                        id: capsChip
                        visible: LockKeys.capsLock
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        height: Math.round(20 * root.uiScale)
                        width: capsRow.implicitWidth + Math.round(14 * root.uiScale)
                        radius: height / 2.5
                        color: urgentSoft
                        border.width: 1
                        border.color: Qt.rgba(Theme.urgent.r, Theme.urgent.g, Theme.urgent.b, 0.38)

                        Row {
                            id: capsRow
                            anchors.centerIn: parent
                            spacing: Math.round(4 * root.uiScale)

                            IconText {
                                text: "keyboard_capslock"
                                font.pixelSize: Math.round(11 * root.uiScale)
                                color: Theme.urgent
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Caps Lock"
                                color: Theme.urgent
                                font.family: Theme.mono
                                font.pixelSize: Math.round(9.5 * root.uiScale)
                                renderType: Text.NativeRendering
                            }
                        }
                    }
                }
            }
        }

        // Action error (if a power action failed).
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: bottomBar.top
            anchors.bottomMargin: Math.round(14 * root.uiScale)
            visible: Session.lastError.length > 0
            text: Session.lastError
            color: Theme.urgent
            font.family: Theme.mono
            font.pixelSize: Math.round(10.5 * root.uiScale)
            renderType: Text.NativeRendering
        }

        // Bottom status + power actions.
        Item {
            id: bottomBar
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: Math.round(34 * root.uiScale)
            anchors.rightMargin: Math.round(34 * root.uiScale)
            anchors.bottomMargin: Math.round(28 * root.uiScale)
            height: Math.round(40 * root.uiScale)

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: Math.round(8 * root.uiScale)

                Rectangle {
                    visible: Battery.present
                    height: Math.round(32 * root.uiScale)
                    width: battRow.implicitWidth + Math.round(20 * root.uiScale)
                    radius: height / 2.5
                    color: Qt.alpha(Theme.bg, 0.42)
                    border.width: 1
                    border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)

                    Row {
                        id: battRow
                        anchors.centerIn: parent
                        spacing: Math.round(6 * root.uiScale)

                        IconText {
                            text: Battery.charging ? "battery_charging_full" : (Battery.low ? "battery_alert" : "battery_full")
                            font.pixelSize: Math.round(14 * root.uiScale)
                            color: Battery.low ? Theme.urgent : Theme.accent
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.batteryLabel
                            color: Theme.subtext
                            font.family: Theme.mono
                            font.pixelSize: Math.round(10 * root.uiScale)
                            renderType: Text.NativeRendering
                        }
                    }
                }

                Rectangle {
                    height: Math.round(32 * root.uiScale)
                    width: netRow.implicitWidth + Math.round(20 * root.uiScale)
                    radius: height / 2.5
                    color: Qt.alpha(Theme.bg, 0.42)
                    border.width: 1
                    border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)

                    Row {
                        id: netRow
                        anchors.centerIn: parent
                        spacing: Math.round(6 * root.uiScale)

                        IconText {
                            text: Network.icon
                            font.pixelSize: Math.round(14 * root.uiScale)
                            color: Network.connected ? Theme.accent : Theme.subtext
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.networkLabel
                            color: Theme.subtext
                            font.family: Theme.mono
                            font.pixelSize: Math.round(10 * root.uiScale)
                            renderType: Text.NativeRendering
                        }
                    }
                }

                Rectangle {
                    height: Math.round(32 * root.uiScale)
                    width: powerRow.implicitWidth + Math.round(20 * root.uiScale)
                    radius: height / 2.5
                    color: Qt.alpha(Theme.bg, 0.42)
                    border.width: 1
                    border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)

                    Row {
                        id: powerRow
                        anchors.centerIn: parent
                        spacing: Math.round(6 * root.uiScale)

                        IconText {
                            text: Power.icon
                            font.pixelSize: Math.round(14 * root.uiScale)
                            color: Theme.accent
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: Power.profileLabel
                            color: Theme.subtext
                            font.family: Theme.mono
                            font.pixelSize: Math.round(10 * root.uiScale)
                            renderType: Text.NativeRendering
                        }
                    }
                }
            }

            Row {
                id: actionRow
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Math.round(8 * root.uiScale)

                Repeater {
                    model: root.powerActions

                    delegate: Rectangle {
                        id: actionBtn
                        required property var modelData

                        readonly property bool confirming: root.confirmAction === actionBtn.modelData.id
                        readonly property bool danger: actionBtn.modelData.id === "shutdown"
                        readonly property bool hovered: actionMouse.containsMouse && !Session.busy

                        width: Math.round(112 * root.uiScale)
                        height: Math.round(38 * root.uiScale)
                        radius: Math.round(10 * root.uiScale)
                        scale: actionMouse.pressed ? 0.97 : 1
                        color: actionBtn.confirming ? Qt.rgba(Theme.urgent.r, Theme.urgent.g, Theme.urgent.b, 0.24) : (actionBtn.hovered ? (actionBtn.danger ? Qt.rgba(Theme.urgent.r, Theme.urgent.g, Theme.urgent.b, 0.14) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)) : (actionBtn.danger ? Qt.rgba(Theme.urgent.r, Theme.urgent.g, Theme.urgent.b, 0.06) : Qt.alpha(Theme.bg, 0.42)))
                        border.width: 1
                        border.color: actionBtn.confirming ? Theme.urgent : (actionBtn.hovered ? (actionBtn.danger ? Qt.rgba(Theme.urgent.r, Theme.urgent.g, Theme.urgent.b, 0.58) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.50)) : (actionBtn.danger ? Qt.rgba(Theme.urgent.r, Theme.urgent.g, Theme.urgent.b, 0.24) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)))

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
                            anchors.centerIn: parent
                            spacing: Math.round(7 * root.uiScale)

                            IconText {
                                text: actionBtn.modelData.icon
                                font.pixelSize: Math.round(16 * root.uiScale)
                                fill: actionBtn.confirming ? 1 : 0
                                color: actionBtn.confirming ? Theme.urgent : (actionBtn.danger ? Theme.urgent : (actionBtn.hovered ? Theme.accent : Theme.subtext))
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: actionBtn.confirming ? "Confirm?" : actionBtn.modelData.label
                                color: actionBtn.confirming ? Theme.urgent : (actionBtn.hovered ? (actionBtn.danger ? Theme.urgent : Theme.accent) : Theme.text)
                                font.family: Theme.mono
                                font.pixelSize: Math.round(10.5 * root.uiScale)
                                font.weight: Font.Medium
                                renderType: Text.NativeRendering
                            }
                        }

                        MouseArea {
                            id: actionMouse
                            anchors.fill: parent
                            enabled: !Session.busy
                            hoverEnabled: true
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: root.handleAction(actionBtn.modelData.id)
                        }
                    }
                }
            }
        }
    }

    SequentialAnimation {
        id: shakeAnim

        NumberAnimation {
            target: cardShake
            property: "x"
            from: 0
            to: -Math.round(7 * root.uiScale)
            duration: 45
        }
        NumberAnimation {
            target: cardShake
            property: "x"
            to: Math.round(7 * root.uiScale)
            duration: 85
        }
        NumberAnimation {
            target: cardShake
            property: "x"
            to: -Math.round(4 * root.uiScale)
            duration: 65
        }
        NumberAnimation {
            target: cardShake
            property: "x"
            to: 0
            duration: 55
        }
    }

    Timer {
        id: actionConfirmTimer
        interval: 3000
        repeat: false
        onTriggered: root.confirmAction = ""
    }
}
