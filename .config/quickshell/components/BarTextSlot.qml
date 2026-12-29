import QtQuick
import qs.theme

// Fixed-width text slot for bar widgets whose value length can change (for
// example 50% vs 100%). The slot keeps the bar layout stable, while
// `barVisualWidth` exposes the real glyph width so BarWidget can size its
// hover/hit frame around the visible content only.
Item {
    id: root

    anchors.verticalCenter: parent.verticalCenter

    property string text: ""
    property string sampleText: "100%"
    property color color: Theme.textSoft
    property int pixelSize: 14
    property real letterSpacing: 0
    property int colorDuration: Theme.durHover

    readonly property alias labelItem: label
    readonly property real barVisualWidth: visible && label.text.length > 0 ? label.implicitWidth : 0

    implicitWidth: Math.ceil(measure.implicitWidth)
    implicitHeight: label.implicitHeight
    width: implicitWidth
    height: implicitHeight

    UiText {
        id: measure
        visible: false
        text: root.sampleText
        font.pixelSize: root.pixelSize
        font.letterSpacing: root.letterSpacing
    }

    UiText {
        id: label
        x: 0
        text: root.text
        color: root.color
        font.pixelSize: root.pixelSize
        font.letterSpacing: root.letterSpacing

        Behavior on color {
            ColorAnimation {
                duration: root.colorDuration
            }
        }
    }
}
