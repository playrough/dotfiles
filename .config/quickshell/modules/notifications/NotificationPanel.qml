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
    readonly property int panelWidth: 360
    readonly property int listCap: Math.max(120, Math.min(420, win.height - 240))

    readonly property var history: Notifications.history
    readonly property int unread: Notifications.unreadCount

    property int selectedIndex: -1
    property bool clearFocused: false

    readonly property var selectedRecord: {
        if (win.selectedIndex < 0 || win.selectedIndex >= win.history.length)
            return null;
        return win.history[win.selectedIndex];
    }

    property real reveal: win.open ? 1 : 0

    function toggle(owner) {
        if (win.open) {
            win.open = false;
            return;
        }
        if (owner) {
            var p = owner.mapToItem(null, owner.width / 2, 0);
            win.anchorX = p.x;
        }
        win.open = true;
    }

    function close() {
        win.open = false;
    }

    function moveSelection(delta) {
        var n = win.history.length;
        if (n === 0) {
            win.selectedIndex = -1;
            return;
        }
        win.clearFocused = false;
        var cur = win.selectedIndex;
        if (cur < 0 || cur >= n)
            cur = delta > 0 ? -1 : n;
        win.selectedIndex = Math.max(0, Math.min(n - 1, cur + delta));
        Qt.callLater(win.ensureSelectedVisible);
    }

    function ensureSelectedVisible() {
        if (win.selectedIndex < 0 || win.selectedIndex >= win.history.length)
            return;
        var item = historyRepeater.itemAt(win.selectedIndex);
        if (!item)
            return;
        var top = item.y;
        var bottom = item.y + item.height;
        var viewTop = flick.contentY;
        var viewBottom = viewTop + flick.height;
        if (top < viewTop)
            flick.contentY = Math.max(0, top - 4);
        else if (bottom > viewBottom) {
            var maxY = Math.max(0, flick.contentHeight - flick.height);
            flick.contentY = Math.min(maxY, bottom - flick.height + 4);
        }
    }

    function handleKey(event) {
        var key = event.key;

        if (key === Qt.Key_Escape) {
            win.close();
            return true;
        }

        if (key === Qt.Key_Tab || key === Qt.Key_Backtab) {
            if (win.history.length > 0)
                win.clearFocused = !win.clearFocused;
            return true;
        }

        if (key === Qt.Key_Return || key === Qt.Key_Enter) {
            if (win.clearFocused) {
                if (win.history.length > 0)
                    Notifications.clearAll();
                win.clearFocused = false;
                win.selectedIndex = -1;
            } else if (win.selectedRecord) {
                Notifications.activateRecord(win.selectedRecord.key);
            }
            return true;
        }

        if (key === Qt.Key_J || key === Qt.Key_Down) {
            win.moveSelection(1);
            return true;
        }
        if (key === Qt.Key_K || key === Qt.Key_Up) {
            win.moveSelection(-1);
            return true;
        }
        if (key === Qt.Key_R) {
            if (win.selectedRecord)
                Notifications.markRead(win.selectedRecord.key);
            return true;
        }
        if (key === Qt.Key_U) {
            if (win.selectedRecord)
                Notifications.markUnread(win.selectedRecord.key);
            return true;
        }
        if (key === Qt.Key_D) {
            if (win.selectedRecord)
                Notifications.remove(win.selectedRecord.key);
            return true;
        }
        if (key === Qt.Key_A) {
            if (win.history.length > 0)
                Notifications.markAllRead();
            return true;
        }
        return false;
    }

    onOpenChanged: {
        if (win.open) {
            win.selectedIndex = win.history.length > 0 ? 0 : -1;
            win.clearFocused = false;
            card.forceActiveFocus();
        } else {
            win.clearFocused = false;
        }
    }

    onHistoryChanged: {
        var n = win.history.length;
        if (n === 0) {
            win.selectedIndex = -1;
            win.clearFocused = false;
        } else if (win.selectedIndex >= n) {
            win.selectedIndex = n - 1;
        } else if (win.selectedIndex < 0 && !win.clearFocused) {
            win.selectedIndex = 0;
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
    WlrLayershell.namespace: "nshell-notification-panel"

    Behavior on reveal {
        NumberAnimation {
            duration: win.open ? Theme.durPanelOpen : Theme.durPanelClose
            easing.type: Theme.easeOut
        }
    }

    // Click outside the card closes the panel.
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

        // Swallow clicks on the card so they don't close the panel.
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

            Item {
                width: parent.width
                height: 24

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: win.unread > 0 ? "Notifications · " + win.unread : "Notifications"
                    color: Theme.text
                    font.family: Theme.mono
                    font.pixelSize: 14
                    font.letterSpacing: 2
                    font.weight: Font.Medium
                    renderType: Text.NativeRendering
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    Item {
                        visible: win.unread > 0
                        width: visible ? 22 : 0
                        height: 22

                        IconText {
                            anchors.centerIn: parent
                            text: "done_all"
                            font.pixelSize: 15
                            color: markAllArea.containsMouse ? Theme.accent : Theme.subtext

                            Behavior on color {
                                ColorAnimation {
                                    duration: Theme.durHover
                                }
                            }
                        }

                        MouseArea {
                            id: markAllArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Notifications.markAllRead()
                        }
                    }

                    Item {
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
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
            }

            Flickable {
                id: flick
                width: parent.width
                height: Math.min(listCol.implicitHeight, win.listCap)
                contentWidth: width
                contentHeight: listCol.implicitHeight
                clip: true
                interactive: listCol.implicitHeight > win.listCap
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.VerticalFlick

                Column {
                    id: listCol
                    width: flick.width
                    spacing: 6

                    Repeater {
                        id: historyRepeater
                        model: win.history

                        delegate: Rectangle {
                            id: entry

                            required property var modelData
                            required property int index

                            readonly property var rec: entry.modelData
                            readonly property bool unread: entry.rec.read !== true
                            readonly property bool critical: entry.rec.critical === true
                            readonly property bool live: Notifications.liveByKey[entry.rec.key] !== undefined
                            readonly property bool selected: win.selectedIndex === entry.index
                            readonly property var visibleActions: {
                                var all = entry.rec.actions || [];
                                var out = [];
                                for (var i = 0; i < all.length; i++) {
                                    var a = all[i];
                                    if (a && a.identifier !== "default" && String(a.text || "").length > 0)
                                        out.push(a);
                                }
                                return out;
                            }

                            width: listCol.width
                            height: entryContent.implicitHeight + 18
                            radius: 8
                            color: "transparent"
                            border.width: 1
                            border.color: entry.critical ? Qt.rgba(Theme.urgent.r, Theme.urgent.g, Theme.urgent.b, entry.selected ? 0.8 : 0.5) : (entry.selected ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.8) : (entryHover.hovered ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.4) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)))

                            Rectangle {
                                id: baseLayer
                                anchors.fill: parent
                                anchors.margins: entry.border.width
                                radius: entry.radius - entry.border.width
                                color: entry.critical ? (entry.unread ? Qt.alpha(Theme.urgent, 0.10) : Qt.alpha(Theme.urgent, 0.05)) : (entry.selected ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12) : (entry.unread ? Qt.alpha(Theme.accent, 0.055) : Qt.alpha(Theme.surface, 0.5)))
                                opacity: entry.critical ? 1 : 1 - hoverLayer.opacity
                            }

                            Rectangle {
                                id: hoverLayer
                                anchors.fill: parent
                                anchors.margins: entry.border.width
                                radius: entry.radius - entry.border.width
                                color: entry.critical ? Qt.alpha(Theme.urgent, 0.10) : (entry.unread ? Qt.alpha(Theme.accent, 0.10) : Qt.alpha(Theme.surfaceHigh, 0.5))
                                opacity: entry.critical ? (entry.selected || entryHover.hovered ? 1 : 0) : (entryHover.hovered && !entry.selected ? 1 : 0)

                                Behavior on opacity {
                                    NumberAnimation {
                                        duration: Theme.durHover
                                        easing.type: Theme.easeOut
                                    }
                                }
                            }

                            HoverHandler {
                                id: entryHover
                            }

                            MouseArea {
                                anchors.fill: parent
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: function (mouse) {
                                    win.selectedIndex = entry.index;
                                    win.clearFocused = false;
                                    if (mouse.button === Qt.RightButton)
                                        Notifications.toggleRead(entry.rec.key);
                                    else
                                        Notifications.activateRecord(entry.rec.key);
                                }
                            }

                            Rectangle {
                                visible: entry.unread
                                width: 6
                                height: 6
                                radius: 3
                                color: entry.critical ? Theme.urgent : Theme.accent
                                anchors.left: parent.left
                                anchors.leftMargin: 9
                                anchors.top: parent.top
                                anchors.topMargin: 14
                            }

                            Column {
                                id: entryContent
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.leftMargin: 22
                                anchors.rightMargin: 30
                                anchors.topMargin: 9
                                spacing: 3

                                Row {
                                    width: parent.width
                                    spacing: 6

                                    Text {
                                        width: Math.max(0, parent.width - entryTime.implicitWidth - 6)
                                        text: entry.rec.appName || "Notification"
                                        color: entry.critical ? Theme.urgent : entry.unread ? Theme.accent : Theme.subtext
                                        font.family: Theme.mono
                                        font.pixelSize: 11
                                        font.letterSpacing: 0.6
                                        elide: Text.ElideRight
                                        renderType: Text.NativeRendering
                                    }

                                    Text {
                                        id: entryTime
                                        text: Notifications.timeLabel(entry.rec.time)
                                        color: Qt.rgba(Theme.subtext.r, Theme.subtext.g, Theme.subtext.b, 0.8)
                                        font.family: Theme.mono
                                        font.pixelSize: 11
                                        font.letterSpacing: 0.4
                                        renderType: Text.NativeRendering
                                    }
                                }

                                Text {
                                    width: parent.width
                                    visible: text.length > 0
                                    text: entry.rec.summary || ""
                                    color: Theme.text
                                    font.family: Theme.mono
                                    font.pixelSize: 13
                                    font.weight: entry.unread ? Font.Medium : Font.Normal
                                    wrapMode: Text.Wrap
                                    renderType: Text.NativeRendering
                                }

                                Text {
                                    width: parent.width
                                    visible: text.length > 0
                                    text: entry.rec.body || ""
                                    color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.62)
                                    font.family: Theme.mono
                                    font.pixelSize: 12
                                    lineHeight: 1.15
                                    wrapMode: Text.Wrap
                                    renderType: Text.NativeRendering
                                }

                                Row {
                                    visible: entry.live && entry.visibleActions.length > 0
                                    spacing: 6

                                    Repeater {
                                        model: entry.live ? entry.visibleActions.slice(0, 3) : []

                                        delegate: Rectangle {
                                            id: actionButton

                                            required property var modelData

                                            width: actionLabel.implicitWidth + 16
                                            height: 22
                                            radius: 5
                                            color: actionArea.containsMouse ? Theme.surfaceHigh : Theme.surfaceLow
                                            border.width: 1
                                            border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.3)

                                            Text {
                                                id: actionLabel
                                                anchors.centerIn: parent
                                                text: actionButton.modelData.text || ""
                                                color: Theme.accent
                                                font.family: Theme.mono
                                                font.pixelSize: 11
                                                font.letterSpacing: 0.4
                                                renderType: Text.NativeRendering
                                            }

                                            MouseArea {
                                                id: actionArea
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: Notifications.invokeRecordAction(entry.rec.key, actionButton.modelData.identifier)
                                            }
                                        }
                                    }
                                }
                            }

                            Item {
                                width: 20
                                height: 20
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.topMargin: 5
                                anchors.rightMargin: 5

                                IconText {
                                    anchors.centerIn: parent
                                    text: "close"
                                    font.pixelSize: 12
                                    color: removeArea.containsMouse ? Theme.urgent : Theme.muted

                                    Behavior on color {
                                        ColorAnimation {
                                            duration: Theme.durHover
                                        }
                                    }
                                }

                                MouseArea {
                                    id: removeArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Notifications.remove(entry.rec.key)
                                }
                            }
                        }
                    }

                    Text {
                        visible: win.history.length === 0
                        width: listCol.width
                        horizontalAlignment: Text.AlignHCenter
                        text: "No notifications"
                        color: Qt.rgba(Theme.subtext.r, Theme.subtext.g, Theme.subtext.b, 0.45)
                        font.family: Theme.mono
                        font.pixelSize: 12
                        topPadding: 12
                        bottomPadding: 12
                        renderType: Text.NativeRendering
                    }
                }
            }

            Rectangle {
                id: clearButton
                width: parent.width
                height: 28
                visible: win.history.length > 0
                radius: 6
                readonly property bool focused: win.clearFocused && win.history.length > 0
                color: (clearArea.containsMouse || focused) ? Qt.alpha(Theme.urgent, 0) : Qt.alpha(Theme.surface, 0.5)
                border.width: 1
                border.color: focused ? Qt.alpha(Theme.urgent, 0.75) : (clearArea.containsMouse ? Qt.rgba(Theme.urgent.r, Theme.urgent.g, Theme.urgent.b, 0.45) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16))

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: entry.border.width
                    radius: entry.radius - entry.border.width
                    color: Qt.alpha(Theme.urgent, 0.045)
                    opacity: (clearArea.containsMouse || clearButton.focused) ? 1 : 0

                    Behavior on opacity {
                        NumberAnimation {
                            duration: Theme.durHover
                            easing.type: Theme.easeOut
                        }
                    }
                }

                Behavior on border.color {
                    ColorAnimation {
                        duration: Theme.durHover
                    }
                }

                Text {
                    anchors.centerIn: parent
                    text: "Clear all"
                    color: (clearArea.containsMouse || clearButton.focused) ? Theme.urgent : Theme.subtext
                    font.family: Theme.mono
                    font.pixelSize: 12
                    font.letterSpacing: 0.5
                    renderType: Text.NativeRendering
                }

                MouseArea {
                    id: clearArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Notifications.clearAll()
                }
            }
        }
    }
}
