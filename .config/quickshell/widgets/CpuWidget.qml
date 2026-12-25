import QtQuick
import qs.theme
import qs.services
import qs.components

BarWidget {
    id: root

    tip: "CPU " + Perf.cpuPercent + "%"
    onActivated: root.bar.togglePanel("cpu", root)

    IconText {
        text: "planner_review"
        color: contentColor
        font.pixelSize: 18
        font.weight: Font.DemiBold
        fill: 1
    }

    UiText {
        text: String(Math.min(100, Perf.cpuPercent)).padStart(2, "0") + "%"
        color: contentColor
        font.pixelSize: 14
    }
}
