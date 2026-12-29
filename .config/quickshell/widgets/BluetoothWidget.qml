import QtQuick
import qs.services
import qs.components
import qs.theme

BarWidget {
    id: root

    visible: Bluetooth.available

    readonly property color iconColor: Bluetooth.connected ? root.contentColor : Qt.alpha(root.contentColor, Bluetooth.enabled ? 0.7 : 0.3)

    padding: 8
    contentSpacing: 4
    tip: Bluetooth.tooltipText

    onActivated: if (root.bar)
        root.bar.togglePanel("bluetooth", root)

    onSecondaryActivated: Bluetooth.toggle()

    IconText {
        text: Bluetooth.icon
        font.pixelSize: 18
        color: root.iconColor

        Behavior on color {
            ColorAnimation {
                duration: 200
            }
        }
    }

    BarTextSlot {
        id: countText
        visible: Bluetooth.connected && Bluetooth.connectedCount > 0
        sampleText: "99"
        text: String(Bluetooth.connectedCount)
        color: root.contentColor
        pixelSize: 14
    }
}
