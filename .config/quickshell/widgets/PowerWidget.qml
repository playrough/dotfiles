import QtQuick
import qs.services
import qs.components
import qs.theme

BarWidget {
    id: root

    visible: Power.available
    padding: 8
    contentSpacing: 4
    tip: Power.tooltipText

    onActivated: if (root.bar)
        root.bar.togglePanel("power", root)

    onSecondaryActivated: Power.cycleProfile()

    IconText {
        text: Power.icon
        font.pixelSize: 18
        color: root.contentColor
        fill: 0

        Behavior on color {
            ColorAnimation {
                duration: Theme.durHover
            }
        }
    }
}
