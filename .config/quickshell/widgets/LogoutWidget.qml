import QtQuick
import qs.services
import qs.components
import qs.theme

BarWidget {
    id: root

    padding: 8
    contentSpacing: 0
    tip: "Session · Lock, log out or power off"

    onActivated: if (root.bar)
        root.bar.togglePanel("logout", root)

    IconText {
        text: "power_settings_new"
        font.pixelSize: 18
        fill: root.hovered ? 1 : 0
        color: root.hovered ? Theme.accent : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.78)
        scale: root.hovered ? 1.06 : 1.0

        Behavior on color {
            ColorAnimation {
                duration: Theme.durHover
            }
        }

        Behavior on scale {
            NumberAnimation {
                duration: Theme.durHover
                easing.type: Easing.OutCubic
            }
        }
    }
}
