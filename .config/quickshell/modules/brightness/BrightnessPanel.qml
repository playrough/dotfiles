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
    readonly property int panelWidth: 300
    property string focusTarget: "slider"

    readonly property var focusOrder: ["slider", "down", "up"]
    property real reveal: win.open ? 1 : 0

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

    function close() {
        if (win.open)
            win.open = false;
    }

    function cycleFocus(delta) {
        var cur = win.focusOrder.indexOf(win.focusTarget);
        if (cur < 0)
            cur = 0;
        var next = (cur + delta + win.focusOrder.length) % win.focusOrder.length;
        win.focusTarget = win.focusOrder[next];
    }

    function handleKey(event) {
        var key = event.key;
        var mods = event.modifiers;
        var shift = (mods & Qt.ShiftModifier) !== 0;
        var dx = (key === Qt.Key_L || key === Qt.Key_Right) ? 1 : ((key === Qt.Key_H || key === Qt.Key_Left) ? -1 : 0);

        if (key === Qt.Key_Escape) {
            win.close();
            return true;
        }
        if (key === Qt.Key_Tab || key === Qt.Key_Backtab) {
            win.cycleFocus((key === Qt.Key_Backtab || shift) ? -1 : 1);
            return true;
        }
        if (key === Qt.Key_J || key === Qt.Key_Down) {
            win.cycleFocus(1);
            return true;
        }
        if (key === Qt.Key_K || key === Qt.Key_Up) {
            win.cycleFocus(-1);
            return true;
        }
        if (dx !== 0) {
            if (!Brightness.available)
                return true;
            if (win.focusTarget === "slider")
                Brightness.step(dx);
            else
                win.cycleFocus(dx);
            return true;
        }
        if (key === Qt.Key_Return || key === Qt.Key_Enter) {
            if (!Brightness.available || win.focusTarget === "slider")
                return true;
            Brightness.step(win.focusTarget === "down" ? -1 : 1);
            return true;
        }
        return false;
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
    WlrLayershell.namespace: "nshell-brightness-panel"

    Behavior on reveal {
        NumberAnimation {
            duration: win.open ? Theme.durPanelOpen : Theme.durPanelClose
            easing.type: Theme.easeOut
        }
    }

    onOpenChanged: {
        if (win.open) {
            win.focusTarget = "slider";
            card.forceActiveFocus();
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
                    text: "Brightness"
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
                        anchors.horizontalCenter: parent.horizontalCenter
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

            // ── status ──────────────────────────────────────────────
            Item {
                width: parent.width
                height: 40

                IconText {
                    id: statusIcon
                    anchors.left: parent.left
                    anchors.leftMargin: 2
                    text: Brightness.icon
                    font.pixelSize: 22
                    color: Brightness.available ? Theme.accent : Qt.rgba(Theme.subtext.r, Theme.subtext.g, Theme.subtext.b, 0.7)
                }

                Column {
                    anchors.left: statusIcon.right
                    anchors.leftMargin: 10
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1

                    Text {
                        width: parent.width
                        text: Brightness.available ? Brightness.percent + "%" : "Unavailable"
                        color: Theme.text
                        font.family: Theme.mono
                        font.pixelSize: 14
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                        renderType: Text.NativeRendering
                    }

                    Text {
                        width: parent.width
                        text: Brightness.available ? "Display backlight" : "No backlight device"
                        color: Theme.subtext
                        font.family: Theme.mono
                        font.pixelSize: 11
                        elide: Text.ElideRight
                        renderType: Text.NativeRendering
                    }
                }
            }

            // ── slider ──────────────────────────────────────────────
            Item {
                id: briSlider

                width: parent.width
                height: 10
                enabled: Brightness.available

                function applyAt(mx) {
                    var pct = Math.max(1, Math.min(100, Math.round(mx / briSlider.width * 100)));
                    Brightness.setPercent(pct);
                }

                Rectangle {
                    id: track

                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 8
                    radius: 4
                    color: Qt.alpha(Theme.accent, .14)
                    border.width: 1
                    border.color: win.focusTarget === "slider" ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.65) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)

                    Rectangle {
                        width: parent.width * Brightness.percent / 100
                        height: parent.height
                        radius: parent.radius
                        color: Brightness.available ? Theme.accent : Theme.muted

                        Behavior on width {
                            NumberAnimation {
                                duration: 100
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: Brightness.available
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onPressed: function (m) {
                        briSlider.applyAt(m.x);
                    }
                    onPositionChanged: function (m) {
                        if (pressed)
                            briSlider.applyAt(m.x);
                    }
                    onWheel: function (w) {
                        Brightness.step(w.angleDelta.y > 0 ? 1 : -1);
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
            }

            // ── step buttons ────────────────────────────────────────
            Row {
                width: parent.width
                spacing: 8

                Rectangle {
                    id: downButton
                    readonly property bool focused: win.focusTarget === "down"
                    width: (parent.width - 8) / 2
                    height: 28
                    radius: 6
                    color: (downArea.containsMouse || downButton.focused) && Brightness.available ? Qt.alpha(Theme.surfaceHigh, .5) : Qt.alpha(Theme.surface, .5)
                    border.width: 1
                    border.color: (downButton.focused || downArea.containsMouse || Brightness.available) && Brightness.available ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, downButton.focused ? 0.8 : 0.35) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)
                    opacity: Brightness.available ? 1 : 0.45

                    Behavior on color {
                        ColorAnimation {
                            duration: Theme.durHover
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        text: "− 5%"
                        color: (downArea.containsMouse || downButton.focused) && Brightness.available ? Theme.accent : Theme.subtext
                        font.family: Theme.mono
                        font.pixelSize: 12
                        renderType: Text.NativeRendering
                    }

                    MouseArea {
                        id: downArea
                        anchors.fill: parent
                        enabled: Brightness.available
                        hoverEnabled: true
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: Brightness.step(-1)
                    }
                }

                Rectangle {
                    id: upButton
                    readonly property bool focused: win.focusTarget === "up"
                    width: (parent.width - 8) / 2
                    height: 28
                    radius: 6
                    color: (upArea.containsMouse || upButton.focused) && Brightness.available ? Qt.alpha(Theme.surfaceHigh, .5) : Qt.alpha(Theme.surface, .5)
                    border.width: 1
                    border.color: (upButton.focused || upArea.containsMouse || Brightness.available) && Brightness.available ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, upButton.focused ? 0.8 : 0.35) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)
                    opacity: Brightness.available ? 1 : 0.45

                    Behavior on color {
                        ColorAnimation {
                            duration: Theme.durHover
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        text: "+ 5%"
                        color: (upArea.containsMouse || upButton.focused) && Brightness.available ? Theme.accent : Theme.subtext
                        font.family: Theme.mono
                        font.pixelSize: 12
                        renderType: Text.NativeRendering
                    }

                    MouseArea {
                        id: upArea
                        anchors.fill: parent
                        enabled: Brightness.available
                        hoverEnabled: true
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: Brightness.step(1)
                    }
                }
            }

            Text {
                visible: !Brightness.available
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                topPadding: 2
                bottomPadding: 2
                text: "No backlight device found"
                color: Qt.rgba(Theme.subtext.r, Theme.subtext.g, Theme.subtext.b, 0.65)
                font.family: Theme.mono
                font.pixelSize: 11
                renderType: Text.NativeRendering
            }
        }
    }
}
