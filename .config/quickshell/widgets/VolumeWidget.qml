import QtQuick
import qs.theme
import qs.services
import qs.components

BarWidget {
    id: root

    readonly property color levelColor: Audio.muted ? Qt.rgba(contentColor.r, contentColor.g, contentColor.b, 0.35) : contentColor
    tip: Audio.muted ? "Muted · " + Audio.volume + "%" : "Audio " + Audio.volume + "%"
    onActivated: root.bar.togglePanel("volume", root)
    onSecondaryActivated: Audio.toggleMute()
    onWheeled: function (delta) {
        Audio.changeVolume(delta > 0 ? 5 : -5);
    }

    IconText {
        text: "graphic_eq"
        color: root.levelColor
        font.pixelSize: 18
        font.weight: Font.Medium
        fill: 1
        Behavior on color {
            ColorAnimation {
                duration: Theme.durHover
            }
        }
    }

    UiText {
        text: String(Audio.volume).padStart(2, "0") + "%"
        color: root.levelColor
        font.pixelSize: 14
        Behavior on color {
            ColorAnimation {
                duration: Theme.durHover
            }
        }
    }
}
