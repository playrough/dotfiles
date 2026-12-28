import QtQuick
import qs.theme

// Static small label. Native rendering keeps FreeType sharp at 9-13px where the
// distance-field default looks soft. Animated text opts out per widget.
Text {
    anchors.verticalCenter: parent.verticalCenter
    renderType: Text.NativeRendering
    color: Theme.textSoft
    font.family: Theme.mono
    font.pixelSize: Theme.labelSize
    font.features: ({
            "zero": 1
        })
}
