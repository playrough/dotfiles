import QtQuick
import qs.theme
import qs.services

Item {
    id: root

    property var bar: null
    property string tip: ""
    property bool interactive: true
    property bool highlight: true
    property int padding: 8
    property int contentSpacing: 4
    property color contentColor: Theme.accent

    signal activated
    signal secondaryActivated
    signal wheeled(int delta)

    default property alias content: row.data
    readonly property alias rowItem: row

    // Width occupied in the bar layout (may include reserved digit space).
    implicitWidth: row.implicitWidth + 2 * root.padding
    implicitHeight: 28

    // Width of the content actually drawn, excluding empty slot space.
    readonly property real visualContentWidth: {
        let total = 0;
        let count = 0;
        for (let i = 0; i < row.children.length; i++) {
            const child = row.children[i];
            if (!child.visible)
                continue;
            let width = child.width;
            if (child.barVisualWidth !== undefined) {
                width = child.barVisualWidth;
            } else if (child.text !== undefined && child.contentWidth !== undefined) {
                width = child.contentWidth;
            }
            if (count > 0)
                total += row.spacing;
            total += Math.max(0, width);
            count++;
        }
        return total;
    }

    readonly property real visualInset: Math.max(0, (row.implicitWidth - root.visualContentWidth) / 2)
    readonly property real hitX: root.visualInset
    readonly property real hitWidth: Math.max(1, root.visualContentWidth + 2 * root.padding)

    readonly property bool hovered: hoverHandler.hovered

    Rectangle {
        id: hoverBackdrop

        x: root.hitX
        width: root.hitWidth
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.topMargin: 1
        anchors.bottomMargin: 1
        radius: 7
        z: -2
        color: root.highlight && root.interactive && hoverHandler.hovered ? Qt.alpha(Theme.accent, 0.14) : "transparent"
        border.width: 1
        border.color: root.highlight && root.interactive && hoverHandler.hovered ? Qt.alpha(Theme.accent, 0.35) : "transparent"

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

    Item {
        id: hitArea

        x: root.hitX
        width: root.hitWidth
        height: parent.height
        z: -1

        HoverHandler {
            id: hoverHandler
        }

        MouseArea {
            id: mouseArea
            anchors.fill: parent
            enabled: root.interactive
            visible: enabled
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton

            onEntered: root.showTip()
            onExited: Tooltip.hide(root)
            onPressed: Tooltip.hide(root)

            onClicked: function (event) {
                if (event.button === Qt.RightButton) {
                    root.secondaryActivated();
                } else {
                    root.activated();
                }
            }
            onWheel: function (event) {
                root.wheeled(event.angleDelta.y);
            }
        }
    }

    Row {
        id: row
        x: root.padding + root.visualInset
        anchors.verticalCenter: parent.verticalCenter
        spacing: root.contentSpacing
    }

    function showTip() {
        if (!root.tip)
            return;
        var top = root.mapToItem(null, root.width / 2, 0);
        var bottom = root.mapToItem(null, root.width / 2, root.height);
        Tooltip.request(root, root.tip, top.x, top.y, bottom.y, root.bar && root.bar.screenName ? root.bar.screenName : "");
    }

    onTipChanged: Tooltip.update(root, root.tip)
    onVisibleChanged: if (!root.visible)
        Tooltip.hide(root)

    Connections {
        target: Tooltip
        function onShownChanged() {
            if (!Tooltip.shown && Tooltip.owner !== null)
                return;
        }
    }
}
