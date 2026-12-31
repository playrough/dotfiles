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

    readonly property real barOffsetX: win.barWindow ? (win.width - win.barWindow.width) / 2 : 0
    readonly property real barOffsetY: win.barWindow ? win.barWindow.margins.top : 12
    readonly property real barBottom: win.barOffsetY + (win.barWindow ? win.barWindow.height : 36)
    readonly property int panelWidth: 280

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

        win.open = true;
    }

    function close(instant) {
        if (!win.open)
            return;
        if (instant === true) {
            win.closeInstant = true;
            win.open = false;
            win.closeInstant = false;
        } else {
            win.open = false;
        }
    }

    function handleKey(event) {
        var key = event.key;
        if (key === Qt.Key_Escape) {
            win.close();
            return true;
        }
        if (key === Qt.Key_J || key === Qt.Key_Down) {
            modeList.moveSelection(1);
            return true;
        }
        if (key === Qt.Key_K || key === Qt.Key_Up) {
            modeList.moveSelection(-1);
            return true;
        }
        if (key === Qt.Key_L || key === Qt.Key_Right) {
            modeList.moveSelection(1);
            return true;
        }
        if (key === Qt.Key_H || key === Qt.Key_Left) {
            modeList.moveSelection(-1);
            return true;
        }
        if (key === Qt.Key_Tab || key === Qt.Key_Backtab) {
            modeList.moveSelection(key === Qt.Key_Backtab ? -1 : 1);
            return true;
        }
        if (key === Qt.Key_Return || key === Qt.Key_Enter) {
            modeList.activateCurrent();
            return true;
        }
        return false;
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
    WlrLayershell.namespace: "nshell-power-panel"

    Behavior on reveal {
        enabled: !win.closeInstant

        NumberAnimation {
            duration: win.open ? Theme.durPanelOpen : Theme.durPanelClose
            easing.type: win.open ? Theme.easePanelOpen : Theme.easePanelClose
        }
    }

    onOpenChanged: {
        if (win.open) {
            modeList.syncCurrent();
            modeList.keyboardActive = true;
            card.forceActiveFocus();
        } else {
            modeList.keyboardActive = false;
        }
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
                    text: "Power"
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
                        anchors.horizontalCenter: parent.horizontalCenter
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

            // ── current profile status ──────────────────────────────
            Item {
                width: parent.width
                height: 40

                IconText {
                    id: statusIcon
                    anchors.left: parent.left
                    anchors.leftMargin: 2
                    text: Power.icon
                    font.pixelSize: 22
                    color: Theme.accent
                }

                Column {
                    anchors.left: statusIcon.right
                    anchors.leftMargin: 10
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1

                    Text {
                        width: parent.width
                        text: Power.profileLabel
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
                            if (!Battery.present)
                                return "Power profile";
                            return Battery.onAc ? "On AC power" : "On battery · " + Battery.pct + "%";
                        }
                        color: Theme.subtextSoft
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
                color: Qt.alpha(Theme.accent, 0.18)
            }

            // ── mode selection ──────────────────────────────────────
            PowerModeList {
                id: modeList
                onPicked: win.close()
            }
        }
    }
}
