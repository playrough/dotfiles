import QtQuick
import qs.theme
import qs.services
import qs.components

BarWidget {
    id: root

    padding: 8
    contentSpacing: 0
    tip: "Wallpaper · right-click for random"

    onActivated: if (root.bar)
        root.bar.togglePanel("wallpaper", root)

    onSecondaryActivated: Wallpaper.applyRandom()

    IconText {
        id: icon
        text: Wallpaper.applying ? "sync" : "wallpaper"
        font.pixelSize: 17
        fill: 1
        color: Wallpaper.applying ? Theme.tertiary : Theme.accent
        scale: root.hovered ? 1.06 : 1.0

        Behavior on scale {
            NumberAnimation {
                duration: Theme.durHover
                easing.type: Easing.OutCubic
            }
        }

        // Chỉ xoay khi đang applying (icon "sync").
        // Khi không applying (icon "wallpaper") → rotation = 0.
        rotation: 0

        RotationAnimator on rotation {
            from: 0
            to: 360
            duration: 900
            loops: Animation.Infinite
            running: Wallpaper.applying
            onRunningChanged: {
                if (!running)
                    icon.rotation = 0;
            }
        }
    }
}
