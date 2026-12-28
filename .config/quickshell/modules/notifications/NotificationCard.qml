import QtQuick
import Quickshell.Services.Notifications
import qs.services
import qs.components
import qs.theme

Rectangle {
    id: root

    property var notif: null

    readonly property var notificationData: root.notif || ({})
    readonly property bool critical: root.notificationData.urgency === NotificationUrgency.Critical

    readonly property var defaultAction: Notifications.defaultActionOf(root.notif)
    readonly property var visibleActions: {
        var all = root.notificationData.actions || [];
        var out = [];
        for (var i = 0; i < all.length; i++) {
            if (all[i] && all[i].identifier !== "default" && String(all[i].text || "").length > 0)
                out.push(all[i]);
        }
        return out;
    }

    readonly property real arrival: Notifications.arrivalMs[root.notificationData.id] || Date.now()
    readonly property string timeText: Notifications.timeLabel(root.arrival)

    readonly property int ttl: Notifications.popupTtl(root.notif)
    readonly property bool counting: root.notif !== null && root.ttl >= 0

    property real now: Date.now()
    readonly property real progress: Notifications.popupProgress(root.notif, root.now)
    readonly property int cornerRadius: 10

    Timer {
        interval: 33
        repeat: true
        running: root.counting
        onTriggered: root.now = Date.now()
    }

    width: 340
    implicitHeight: Math.ceil(layout.implicitHeight + 24)
    height: root.implicitHeight
    radius: root.cornerRadius
    color: root.critical ? Qt.alpha(Theme.urgent, 0.14) : Qt.alpha(Theme.bg, .5)
    border.width: 1
    border.color: root.critical ? Qt.alpha(Theme.urgent, 0.8) : Qt.alpha(Theme.accent, 0.35)

    // Clicking the card invokes the default action, or dismisses when none.
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: Notifications.activate(root.notif)
    }

    Column {
        id: layout
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 12
        spacing: 6

        Item {
            width: parent.width
            height: 20

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                IconText {
                    text: root.critical ? "warning" : "notifications"
                    font.pixelSize: 14
                    color: root.critical ? Theme.urgent : Theme.accent
                }

                UiText {
                    id: appLabel
                    text: root.notificationData.appName || "Notification"
                    color: Theme.subtextSoft
                    font.pixelSize: 11
                    font.letterSpacing: 0.8
                    elide: Text.ElideRight
                    width: Math.min(implicitWidth, 210)
                }
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8

                UiText {
                    text: root.timeText
                    color: Theme.subtextSoft
                    font.pixelSize: 11
                    font.letterSpacing: 0.5
                }

                Item {
                    width: 18
                    height: 18

                    IconText {
                        anchors.centerIn: parent
                        text: "close"
                        font.pixelSize: 13
                        color: closeArea.containsMouse
                            ? (root.critical ? Theme.textSoft : Theme.urgent)
                            : (root.critical ? Qt.alpha(Theme.urgent, 0.78) : Theme.subtextSoft)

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
                        onClicked: Notifications.dismiss(root.notif)
                    }
                }
            }
        }

        Text {
            width: parent.width
            visible: text.length > 0
            text: root.notificationData.summary || ""
            color: Theme.textSoft
            font.family: Theme.mono
            font.pixelSize: 14
            font.weight: Font.Medium
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            renderType: Text.NativeRendering
        }

        Text {
            width: parent.width
            visible: text.length > 0
            text: root.notificationData.body || ""
            color: Theme.subtextSoft
            font.family: Theme.mono
            font.pixelSize: 12
            lineHeight: 1.15
            wrapMode: Text.Wrap
            maximumLineCount: 4
            elide: Text.ElideRight
            renderType: Text.NativeRendering
        }

        Row {
            visible: root.visibleActions.length > 0
            spacing: 6

            Repeater {
                model: root.visibleActions.slice(0, 2)

                delegate: Rectangle {
                    id: actionButton

                    required property var modelData
                    readonly property bool hovered: actionArea.containsMouse

                    width: actionLabel.implicitWidth + 16
                    height: 22
                    radius: 5
                    color: actionButton.hovered ? Theme.surfaceHigh : Theme.surface
                    border.width: 1
                    border.color: Qt.alpha(Theme.accent, 0.3)

                    UiText {
                        id: actionLabel
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: actionButton.modelData.text || ""
                        color: Theme.accent
                        font.pixelSize: 11
                        font.letterSpacing: 0.5
                    }

                    MouseArea {
                        id: actionArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Notifications.invokeAction(root.notif, actionButton.modelData)
                    }
                }
            }
        }
    }

    Item {
        id: countdown

        visible: root.counting
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        width: Math.max(0, root.width * root.progress)
        height: 4
        clip: true
        z: 2

        Behavior on width {
            NumberAnimation {
                duration: 150
                easing.type: Easing.Linear
            }
        }

        Rectangle {
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            width: root.width
            height: root.cornerRadius * 2
            radius: root.cornerRadius
            color: root.critical ? Theme.urgent : Theme.accent
        }
    }
}
