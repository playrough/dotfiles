import QtQuick
import qs.services
import qs.components
import qs.theme

BarWidget {
    id: root

    visible: Brightness.available
    padding: 8
    contentSpacing: 5
    tip: Brightness.tooltipText

    onActivated: if (root.bar)
        root.bar.togglePanel("brightness", root)

    onWheeled: function (delta) {
        Brightness.step(delta);
    }

    IconText {
        text: Brightness.icon
        font.pixelSize: 18
        color: root.contentColor
    }

    BarTextSlot {
        id: brightnessText
        sampleText: "100%"
        text: String(Brightness.percent).padStart(2, "0") + "%"
        color: root.contentColor
        pixelSize: 14
    }
}
