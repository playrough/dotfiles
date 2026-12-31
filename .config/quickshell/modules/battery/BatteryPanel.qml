import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components
import qs.theme
import "../power"

PanelWindow {
    id: win

    property var barWindow: null
    property real anchorX: 0
    property bool open: false
    property bool centered: false

    readonly property real barOffsetX: win.barWindow ? (win.width - win.barWindow.width) / 2 : 0
    readonly property real barOffsetY: win.barWindow ? win.barWindow.margins.top : 12
    readonly property real barBottom: win.barOffsetY + (win.barWindow ? win.barWindow.height : 36)
    readonly property int panelWidth: 320

    readonly property string battIcon: {
        if (Battery.charging)
            return "battery_charging_full";
        if (Battery.low)
            return "battery_alert";
        return "battery_full";
    }

    readonly property color battColor: Battery.low ? Theme.urgent : Theme.accent

    readonly property var detailRows: {
        var rows = [];
        if (!Battery.present)
            return rows;

        rows.push({
            label: "Status",
            value: Battery.stateLabel
        });

        if (Battery.hasTime) {
            rows.push({
                label: Battery.charging ? "Time to full" : "Time left",
                value: Battery.timeStr
            });
        }

        if (Battery.rateW !== 0) {
            rows.push({
                label: "Power",
                value: (Battery.rateW > 0 ? "+" : "") + Battery.rateW.toFixed(1) + " W"
            });
        }

        if (Battery.healthSupported && Battery.health > 0) {
            rows.push({
                label: "Health",
                value: Battery.health + "%"
            });
        }

        if (Battery.capacityWh > 0) {
            rows.push({
                label: "Capacity",
                value: Battery.capacityWh.toFixed(1) + " Wh"
            });
        }

        rows.push({
            label: "Source",
            value: Battery.onAc ? "AC adapter" : "Battery"
        });

        return rows;
    }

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
    WlrLayershell.namespace: "nshell-battery-panel"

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
                    text: "Battery"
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

            // ── battery summary ─────────────────────────────────────
            Item {
                width: parent.width
                height: visible ? 48 : 0
                visible: Battery.present

                IconText {
                    id: statusIcon
                    anchors.left: parent.left
                    anchors.leftMargin: 2
                    text: win.battIcon
                    font.pixelSize: 26
                    color: win.battColor
                }

                Column {
                    anchors.left: statusIcon.right
                    anchors.leftMargin: 10
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1

                    Text {
                        width: parent.width
                        text: Battery.pct + "%"
                        color: Theme.textSoft
                        font.family: Theme.mono
                        font.pixelSize: 17
                        font.weight: Font.Medium
                        renderType: Text.NativeRendering
                    }

                    Text {
                        width: parent.width
                        text: Battery.stateLabel
                        color: Battery.low ? Theme.urgent : Theme.subtextSoft
                        font.family: Theme.mono
                        font.pixelSize: 11
                        elide: Text.ElideRight
                        renderType: Text.NativeRendering
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 8
                radius: 4
                visible: Battery.present
                color: Qt.alpha(Theme.accent, .14)
                border.width: 1
                border.color: Qt.alpha(Theme.accent, 0.14)

                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.margins: 1
                    width: Math.max(0, (parent.width - 2) * Battery.frac)
                    radius: Math.max(0, parent.radius - 1)
                    color: win.battColor

                    Behavior on width {
                        NumberAnimation {
                            duration: 300
                            easing.type: Easing.OutCubic
                        }
                    }
                }
            }

            Column {
                width: parent.width
                spacing: 3
                visible: win.detailRows.length > 0

                Repeater {
                    model: win.detailRows

                    delegate: Item {
                        required property var modelData

                        width: parent.width
                        height: 16

                        Text {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            width: 92
                            text: modelData.label
                            color: Theme.subtextSoft
                            font.family: Theme.mono
                            font.pixelSize: 11
                            font.letterSpacing: 0.4
                            renderType: Text.NativeRendering
                        }

                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: 96
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.value
                            color: Theme.textSoft
                            font.family: Theme.mono
                            font.pixelSize: 11
                            elide: Text.ElideRight
                            renderType: Text.NativeRendering
                        }
                    }
                }
            }

            Text {
                visible: !Battery.present
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                topPadding: 6
                bottomPadding: 6
                text: "No battery detected"
                color: Qt.alpha(Theme.subtext, 0.65)
                font.family: Theme.mono
                font.pixelSize: 11
                renderType: Text.NativeRendering
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Qt.alpha(Theme.accent, 0.18)
            }

            // ── power profile ───────────────────────────────────────
            PowerModeList {
                id: modeList
                headerText: "POWER MODE"
                onPicked: win.close()
            }
        }
    }
}
