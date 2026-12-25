import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.theme

PanelWindow {
    id: win

    property bool mapped: false
    property real exitFloor: 0

    readonly property var popups: Notifications.popups

    visible: win.mapped
    color: "transparent"
    anchors.top: true
    anchors.right: true
    margins.top: 58
    margins.right: 12
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "nshell-notifications"
    mask: Region {
        item: list
    }

    implicitWidth: 340
    implicitHeight: Math.max(1, list.contentHeight, win.exitFloor)

    ListModel {
        id: cards
    }

    function indexOfId(id) {
        for (var i = 0; i < cards.count; i++) {
            if (cards.get(i).nid === id)
                return i;
        }
        return -1;
    }

    function snapshot(n) {
        if (!n)
            return null;

        var actions = [];
        var src = n.actions || [];
        for (var i = 0; i < src.length; i++) {
            if (!src[i])
                continue;
            actions.push({
                identifier: String(src[i].identifier || ""),
                text: String(src[i].text || "")
            });
        }

        return {
            id: n.id,
            key: Notifications.keyByLiveId[n.id] || "",
            appName: n.appName || "",
            summary: n.summary || "",
            body: n.body || "",
            urgency: Number(n.urgency) || 0,
            expireTimeout: n.expireTimeout === undefined || n.expireTimeout === null ? -1 : Number(n.expireTimeout),
            actions: actions
        };
    }

    function sync() {
        var incoming = win.popups;

        for (var i = cards.count - 1; i >= 0; i--) {
            var id = cards.get(i).nid;
            var keep = false;
            for (var k = 0; k < incoming.length; k++) {
                if (incoming[k] && incoming[k].id === id) {
                    keep = true;
                    break;
                }
            }
            if (!keep) {
                win.exitFloor = Math.max(win.exitFloor, list.contentHeight);
                exitHold.restart();
                cards.remove(i);
            }
        }

        for (var j = 0; j < incoming.length; j++) {
            var n = incoming[j];
            if (!n)
                continue;

            var snap = win.snapshot(n);
            if (!snap)
                continue;

            var cur = win.indexOfId(snap.id);
            if (cur < 0) {
                cards.insert(j, {
                    nid: snap.id,
                    notif: snap
                });
            } else {
                cards.setProperty(cur, "notif", snap);
                if (cur !== j)
                    cards.move(cur, j, 1);
            }
        }
    }

    onPopupsChanged: {
        if (popups.length > 0) {
            unmapTimer.stop();
            if (!mapped) {
                mapped = true;
                Qt.callLater(win.sync);
                return;
            }
        } else {
            unmapTimer.restart();
        }
        sync();
    }

    Component.onCompleted: {
        sync();
        mapped = popups.length > 0;
    }

    Timer {
        id: unmapTimer
        interval: 300
        onTriggered: if (win.popups.length === 0)
            win.mapped = false
    }

    Timer {
        id: exitHold
        interval: 240
        onTriggered: win.exitFloor = 0
    }

    ListView {
        id: list
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: contentHeight
        spacing: 8
        interactive: false
        model: cards

        add: Transition {
            ParallelAnimation {
                NumberAnimation {
                    property: "opacity"
                    from: 0
                    to: 1
                    duration: 180
                    easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    property: "x"
                    from: 24
                    to: 0
                    duration: 200
                    easing.type: Easing.OutCubic
                }
            }
        }

        remove: Transition {
            ParallelAnimation {
                NumberAnimation {
                    property: "opacity"
                    to: 0
                    duration: 150
                    easing.type: Easing.InCubic
                }
                NumberAnimation {
                    property: "x"
                    to: 28
                    duration: 160
                    easing.type: Easing.InCubic
                }
            }
        }

        displaced: Transition {
            NumberAnimation {
                property: "y"
                duration: 180
                easing.type: Easing.OutCubic
            }
        }

        delegate: Item {
            id: delegate

            required property int nid
            required property var notif

            width: ListView.view.width
            height: Math.ceil(card.implicitHeight)

            HoverHandler {
                id: cardHover
                onHoveredChanged: {
                    if (cardHover.hovered)
                        Notifications.hold(delegate.notif);
                    else
                        Notifications.release(delegate.notif);
                }
            }

            NotificationCard {
                id: card
                width: parent.width
                notif: delegate.notif
            }
        }
    }
}
