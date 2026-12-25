import QtQuick
import qs.theme

// Material Symbols glyph. Distance-field rendering stays crisp when the glyph
// scales or animates; callers set text, size and colour.
Text {
    id: root

    property real fill: 0

    anchors.verticalCenter: parent.verticalCenter
    renderType: Text.QtRendering
    color: Theme.accent
    font.family: Theme.material
    font.pixelSize: Theme.glyphSize
    font.variableAxes: ({
            "FILL": root.fill
        })
}
