import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components
import qs.theme

PanelWindow {
    id: root

    readonly property bool needsInput: Bluetooth.pairPromptKind === "passkey" || Bluetooth.pairPromptKind === "pin"
    readonly property bool isDisplay: Bluetooth.pairPromptKind === "display" || Bluetooth.pairPromptKind === "displayPin"
    readonly property bool isConfirm: Bluetooth.pairPromptKind === "confirm"
    readonly property bool isAuth: Bluetooth.pairPromptKind === "auth"

    function formatPasskey(value) {
        var s = String(value || "");
        if (s.length === 6 && Bluetooth.pairPromptKind !== "displayPin")
            return s.slice(0, 3) + " " + s.slice(3);
        return s;
    }

    function focusPrompt() {
        Qt.callLater(function () {
            if (!Bluetooth.pairPromptActive)
                return;
            if (root.needsInput)
                inputField.forceActiveFocus();
            else
                card.forceActiveFocus();
        });
    }

    function accept() {
        if (root.isDisplay)
            return;
        if (root.needsInput) {
            if (inputField.text.length === 0)
                return;
            Bluetooth.answerPairPrompt(true, inputField.text);
            return;
        }
        if (root.isConfirm || root.isAuth)
            Bluetooth.answerPairPrompt(true, "");
    }

    function reject() {
        Bluetooth.rejectPairPrompt();
    }

    visible: Bluetooth.pairPromptActive
    color: "transparent"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: Bluetooth.pairPromptActive ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "nshell-bluetooth-pairing"

    Connections {
        target: Bluetooth

        function onPairPromptActiveChanged() {
            if (!Bluetooth.pairPromptActive)
                return;
            inputField.text = "";
            root.focusPrompt();
        }

        function onPairPromptKindChanged() {
            if (!Bluetooth.pairPromptActive)
                return;
            inputField.text = "";
            root.focusPrompt();
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(Theme.bg, .42)
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onClicked: {}
    }

    Rectangle {
        id: card

        anchors.centerIn: parent
        width: 380
        height: col.implicitHeight + 40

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

        radius: 12
        color: Qt.alpha(Theme.bg, .5)
        border.width: 1
        border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)
        clip: true
        focus: Bluetooth.pairPromptActive && !root.needsInput

        Keys.onPressed: function (event) {
            if (event.key === Qt.Key_Escape) {
                root.reject();
                event.accepted = true;
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                root.accept();
                event.accepted = true;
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
            anchors.margins: 20
            spacing: 14

            // ── header ──────────────────────────────────────────────
            Item {
                width: parent.width
                height: 26

                IconText {
                    id: headIcon
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "bluetooth_searching"
                    font.pixelSize: 20
                    color: Theme.accent
                }

                Text {
                    anchors.left: headIcon.right
                    anchors.leftMargin: 8
                    anchors.right: closeArea.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: "BLUETOOTH PAIRING"
                    color: Theme.text
                    font.family: Theme.mono
                    font.pixelSize: 12
                    font.letterSpacing: 1.6
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                    renderType: Text.NativeRendering
                }

                Item {
                    id: closeArea
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 22
                    height: 22

                    IconText {
                        anchors.centerIn: parent
                        text: "close"
                        font.pixelSize: 14
                        color: closeMouse.containsMouse ? Theme.urgent : Theme.subtext

                        Behavior on color {
                            ColorAnimation {
                                duration: Theme.durHover
                            }
                        }
                    }

                    MouseArea {
                        id: closeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.reject()
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
            }

            // ── device ──────────────────────────────────────────────
            Item {
                width: parent.width
                height: 34

                IconText {
                    id: deviceIcon
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "devices"
                    font.pixelSize: 18
                    color: Theme.subtext
                }

                Column {
                    anchors.left: deviceIcon.right
                    anchors.leftMargin: 8
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1

                    Text {
                        width: parent.width
                        text: Bluetooth.pairPromptDeviceName
                        color: Theme.text
                        font.family: Theme.mono
                        font.pixelSize: 13
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                        renderType: Text.NativeRendering
                    }

                    Text {
                        width: parent.width
                        visible: Bluetooth.pairPromptDeviceAddress !== ""
                        text: Bluetooth.pairPromptDeviceAddress
                        color: Theme.subtext
                        font.family: Theme.mono
                        font.pixelSize: 10
                        elide: Text.ElideRight
                        renderType: Text.NativeRendering
                    }
                }
            }

            // ── prompt body ─────────────────────────────────────────
            Text {
                visible: root.isConfirm
                width: parent.width
                text: "Confirm the passkey shown on both devices."
                color: Theme.text
                font.family: Theme.mono
                font.pixelSize: 12
                wrapMode: Text.Wrap
                renderType: Text.NativeRendering
            }

            Rectangle {
                visible: root.isConfirm || root.isDisplay
                width: parent.width
                height: 64
                radius: 8
                color: Qt.alpha(Theme.surface, .5)
                border.width: 1
                border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)

                Column {
                    anchors.centerIn: parent
                    spacing: 3

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Bluetooth.pairPromptKind === "displayPin" ? "PIN CODE" : (root.isDisplay ? "PASSKEY" : "CONFIRM PASSKEY")
                        color: Theme.subtext
                        font.family: Theme.mono
                        font.pixelSize: 9
                        font.letterSpacing: 1.4
                        renderType: Text.NativeRendering
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.formatPasskey(Bluetooth.pairPromptPasskey)
                        color: Theme.accent
                        font.family: Theme.mono
                        font.pixelSize: 28
                        font.letterSpacing: 3
                        font.weight: Font.Medium
                        renderType: Text.NativeRendering
                    }
                }
            }

            Text {
                visible: root.isDisplay
                width: parent.width
                text: Bluetooth.pairPromptKind === "displayPin"
                    ? "Enter this PIN code on the device. This dialog closes when pairing finishes."
                    : "Enter this passkey on the device. This dialog closes when pairing finishes."
                color: Theme.subtext
                font.family: Theme.mono
                font.pixelSize: 11
                wrapMode: Text.Wrap
                renderType: Text.NativeRendering
            }

            Text {
                visible: root.isAuth
                width: parent.width
                text: "Authorize this device to pair?"
                color: Theme.text
                font.family: Theme.mono
                font.pixelSize: 12
                wrapMode: Text.Wrap
                renderType: Text.NativeRendering
            }

            Text {
                visible: root.isAuth && Bluetooth.pairPromptService !== ""
                width: parent.width
                text: Bluetooth.pairPromptService !== "" ? "Service · " + Bluetooth.pairPromptService : ""
                color: Theme.subtext
                font.family: Theme.mono
                font.pixelSize: 10
                elide: Text.ElideRight
                renderType: Text.NativeRendering
            }

            Text {
                visible: root.needsInput
                width: parent.width
                text: Bluetooth.pairPromptKind === "passkey"
                    ? "Enter the passkey shown on the device."
                    : "Enter the PIN code for the device."
                color: Theme.text
                font.family: Theme.mono
                font.pixelSize: 12
                wrapMode: Text.Wrap
                renderType: Text.NativeRendering
            }

            Rectangle {
                visible: root.needsInput
                width: parent.width
                height: 42
                radius: 8
                color: Qt.alpha(Theme.surface, .5)
                border.width: 1
                border.color: inputField.activeFocus ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.7) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25)

                TextInput {
                    id: inputField

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    height: parent.height
                    verticalAlignment: TextInput.AlignVCenter
                    horizontalAlignment: TextInput.AlignHCenter
                    color: Theme.text
                    selectionColor: Theme.accent
                    selectedTextColor: Theme.onAccent
                    font.family: Theme.mono
                    font.pixelSize: 18
                    font.letterSpacing: 2
                    maximumLength: Bluetooth.pairPromptKind === "passkey" ? 6 : 16
                    inputMethodHints: Bluetooth.pairPromptKind === "passkey" ? Qt.ImhDigitsOnly : Qt.ImhNoAutoUppercase
                    clip: true

                    cursorDelegate: Rectangle {
                        width: 1
                        color: Theme.accent
                    }

                    onTextChanged: {
                        var cleaned = Bluetooth.pairPromptKind === "passkey"
                            ? text.replace(/[^0-9]/g, "")
                            : text.replace(/[^0-9A-Za-z]/g, "");
                        if (cleaned !== text) {
                            text = cleaned;
                            cursorPosition = text.length;
                        }
                    }

                    onAccepted: root.accept()

                    Keys.onEscapePressed: function (event) {
                        root.reject();
                        event.accepted = true;
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: inputField.text.length === 0
                    text: Bluetooth.pairPromptKind === "passkey" ? "0 – 999999" : "PIN"
                    color: Qt.rgba(Theme.subtext.r, Theme.subtext.g, Theme.subtext.b, 0.55)
                    font.family: Theme.mono
                    font.pixelSize: 12
                    renderType: Text.NativeRendering
                }
            }

            // ── actions ─────────────────────────────────────────────
            Row {
                width: parent.width
                height: 30
                spacing: 8

                Rectangle {
                    width: root.isDisplay ? parent.width : (parent.width - 8) / 2
                    height: parent.height
                    radius: 7
                    color: rejectMouse.containsMouse ? Qt.rgba(Theme.urgent.r, Theme.urgent.g, Theme.urgent.b, 0.16) : Qt.alpha(Theme.surface, .5)
                    border.width: 1
                    border.color: rejectMouse.containsMouse ? Qt.rgba(Theme.urgent.r, Theme.urgent.g, Theme.urgent.b, 0.55) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.2)

                    Text {
                        anchors.centerIn: parent
                        text: root.isDisplay ? "Cancel pairing" : (root.needsInput ? "Cancel" : "Reject")
                        color: rejectMouse.containsMouse ? Theme.urgent : Theme.text
                        font.family: Theme.mono
                        font.pixelSize: 11
                        renderType: Text.NativeRendering
                    }

                    MouseArea {
                        id: rejectMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.reject()
                    }
                }

                Rectangle {
                    visible: !root.isDisplay
                    width: visible ? (parent.width - 8) / 2 : 0
                    height: parent.height
                    radius: 7
                    opacity: root.needsInput && inputField.text.length === 0 ? 0.45 : 1
                    color: acceptMouse.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.28) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)
                    border.width: 1
                    border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.5)

                    Text {
                        anchors.centerIn: parent
                        text: root.isConfirm ? "Confirm" : (root.isAuth ? "Authorize" : "Confirm")
                        color: Theme.accent
                        font.family: Theme.mono
                        font.pixelSize: 11
                        renderType: Text.NativeRendering
                    }

                    MouseArea {
                        id: acceptMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !root.needsInput || inputField.text.length > 0
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: root.accept()
                    }
                }
            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: root.isDisplay
                    ? "Esc · cancel pairing"
                    : (root.needsInput ? "Esc · cancel    Enter · confirm" : "Esc · reject    Enter · confirm")
                color: Qt.rgba(Theme.subtext.r, Theme.subtext.g, Theme.subtext.b, 0.6)
                font.family: Theme.mono
                font.pixelSize: 9
                renderType: Text.NativeRendering
            }
        }
    }
}

