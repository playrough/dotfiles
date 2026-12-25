pragma Singleton

import QtQuick
import Quickshell
import qs.theme

Singleton {
    id: root

    property string text: ""
    property bool shown: false
    property string screenName: ""
    property var owner: null
    property real anchorX: 0
    property real anchorTopY: 0
    property real anchorBottomY: 0
    property int delay: Theme.durTooltip

    property var pendingOwner: null
    property string pendingText: ""
    property string pendingScreenName: ""
    property real pendingX: 0
    property real pendingTopY: 0
    property real pendingBottomY: 0

    function request(widget, value, x, topY, bottomY, screenName) {
        if (!value) {
            root.hide(widget);
            return;
        }

        var targetScreen = screenName ? String(screenName) : "";

        if (root.shown && root.owner === widget) {
            root.text = value;
            root.screenName = targetScreen;
            root.anchorX = x;
            root.anchorTopY = topY;
            root.anchorBottomY = bottomY;
            return;
        }

        if (root.owner && root.owner !== widget) {
            root.shown = false;
            root.screenName = "";
        }

        root.pendingOwner = widget;
        root.pendingText = value;
        root.pendingScreenName = targetScreen;
        root.pendingX = x;
        root.pendingTopY = topY;
        root.pendingBottomY = bottomY;
        delayTimer.restart();
    }

    function update(widget, value) {
        if (root.owner === widget) {
            if (!value) {
                root.hide(widget);
                return;
            }
            root.text = value;
            return;
        }
        if (root.pendingOwner === widget) {
            if (!value) {
                root.hide(widget);
                return;
            }
            root.pendingText = value;
        }
    }

    function hide(widget) {
        if (widget !== undefined && widget !== null && widget !== root.owner && widget !== root.pendingOwner)
            return;

        delayTimer.stop();

        if (widget === undefined || widget === null || widget === root.owner) {
            root.shown = false;
            root.screenName = "";
            root.owner = null;
        }
        if (widget === undefined || widget === null || widget === root.pendingOwner) {
            root.pendingOwner = null;
            root.pendingText = "";
            root.pendingScreenName = "";
        }
    }

    Timer {
        id: delayTimer
        interval: root.delay
        repeat: false
        onTriggered: {
            if (!root.pendingOwner || !root.pendingText)
                return;
            root.owner = root.pendingOwner;
            root.text = root.pendingText;
            root.screenName = root.pendingScreenName;
            root.anchorX = root.pendingX;
            root.anchorTopY = root.pendingTopY;
            root.anchorBottomY = root.pendingBottomY;
            root.shown = true;
        }
    }
}
