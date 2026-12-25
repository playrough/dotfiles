import QtQuick
import qs.services
import qs.components
import qs.theme

BarWidget {
    id: root

    readonly property int unread: Notifications.unreadCount
    readonly property bool hasUnread: root.unread > 0
    readonly property bool silenced: Notifications.dnd === true

    readonly property string tooltipText: root.unread > 0 ? root.unread + (root.unread === 1 ? " unread notification" : " unread notifications") : "No unread notifications"

    // Keep the hover frame tight around the bell, expanding only when the badge shows.
    padding: 8
    contentSpacing: 0
    tip: root.silenced ? root.tooltipText + " · silenced" : root.tooltipText

    onActivated: if (root.bar)
        root.bar.togglePanel("notifications", root)

    // Right-click toggles Do Not Disturb.
    onSecondaryActivated: Notifications.dnd = !Notifications.dnd

    Item {
        width: bellIcon.implicitWidth
        height: 28
        clip: false

        IconText {
            id: bellIcon

            anchors.horizontalCenter: parent.horizontalCenter
            text: root.silenced ? "notifications_off" : "notifications"
            font.pixelSize: 16
            fill: 0
            color: root.hasUnread && !root.silenced ? root.contentColor : Qt.rgba(root.contentColor.r, root.contentColor.g, root.contentColor.b, 0.4)

            Behavior on color {
                ColorAnimation {
                    duration: 150
                }
            }
        }

        Rectangle {
            id: badge

            readonly property string label: root.unread > 99 ? "99" : String(root.unread)

            visible: root.hasUnread
            width: 16
            height: 16
            radius: 8
            color: Theme.accent
            z: 10

            // Tràn ra ngoài phải và lên trên — không ảnh hưởng layout
            anchors.horizontalCenter: bellIcon.horizontalCenter
            anchors.horizontalCenterOffset: 10
            anchors.verticalCenter: bellIcon.verticalCenter
            anchors.verticalCenterOffset: -8

            Text {
                id: badgeTxt
                anchors.centerIn: parent
                text: badge.label
                color: Theme.bg
                font.family: Theme.mono
                font.pixelSize: 10
                font.weight: Font.Bold
                renderType: Text.NativeRendering
            }
        }
    }
}
