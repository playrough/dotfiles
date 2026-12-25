import QtQuick
import qs.theme

// Circular progress ring drawn with Canvas. Repaints only when its inputs
// change, so a dashboard full of rings stays quiet between samples.
Item {
    id: root

    property real value: 0
    property string title: ""
    property string detail: ""
    property color ringColor: Theme.accent
    property color trackColor: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
    property bool available: true
    property real size: 100
    property real lineWidth: 5

    readonly property real ratio: Math.max(0, Math.min(1, (Number(value) || 0) / 100))

    implicitWidth: size
    implicitHeight: size + 4 + labels.implicitHeight + 2

    Canvas {
        id: canvas

        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        width: root.size
        height: root.size
        antialiasing: true

        onPaint: {
            var ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);

            var cx = width / 2;
            var cy = height / 2;
            var r = Math.max(1, width / 2 - root.lineWidth / 2 - 1);
            var start = -Math.PI / 2;

            ctx.lineWidth = root.lineWidth;
            ctx.lineCap = "round";

            ctx.beginPath();
            ctx.arc(cx, cy, r, 0, Math.PI * 2);
            ctx.strokeStyle = root.trackColor;
            ctx.stroke();

            if (root.available && root.ratio > 0) {
                ctx.beginPath();
                ctx.arc(cx, cy, r, start, start + Math.PI * 2 * root.ratio);
                ctx.strokeStyle = root.ringColor;
                ctx.stroke();
            }
        }

        Component.onCompleted: requestPaint()
    }

    onValueChanged: canvas.requestPaint()
    onAvailableChanged: canvas.requestPaint()
    onRingColorChanged: canvas.requestPaint()
    onTrackColorChanged: canvas.requestPaint()
    onSizeChanged: canvas.requestPaint()
    onLineWidthChanged: canvas.requestPaint()

    Text {
        anchors.centerIn: canvas
        text: root.available ? Math.round(root.ratio * 100) + "%" : "--"
        color: root.available ? Theme.text : Qt.rgba(Theme.subtext.r, Theme.subtext.g, Theme.subtext.b, 0.55)
        font.family: Theme.mono
        font.pixelSize: Math.max(13, Math.round(root.size * 0.18))
        font.weight: Font.Medium
        renderType: Text.NativeRendering
    }

    Column {
        id: labels
        anchors.top: canvas.bottom
        anchors.topMargin: 4
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 1

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.title
            color: Theme.text
            font.family: Theme.mono
            font.pixelSize: 11
            font.letterSpacing: 1
            renderType: Text.NativeRendering
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: root.detail.length > 0
            text: root.detail
            color: Theme.subtext
            font.family: Theme.mono
            font.pixelSize: 10
            renderType: Text.NativeRendering
        }
    }
}
