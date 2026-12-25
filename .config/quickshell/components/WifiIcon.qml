import QtQuick
import qs.theme

// Wi-Fi indicator drawn with Canvas: one dot and three concentric arcs.
// Lit arcs follow signal strength, while offline/off shows a muted silhouette
// with a slash. Repaints only when an input changes; no timers are involved.
Item {
    id: root

    property int signalStrength: 0
    property bool connected: false
    property bool radioEnabled: true
    property color color: Theme.accent
    property real size: 18

    implicitWidth: size
    implicitHeight: size
    width: size
    height: size

    Behavior on color {
        ColorAnimation {
            duration: Theme.durHover
        }
    }

    function alphaColor(c, a) {
        return Qt.rgba(c.r, c.g, c.b, c.a * a);
    }

    Canvas {
        id: canvas

        anchors.fill: parent
        antialiasing: true

        Component.onCompleted: requestPaint()

        onPaint: {
            var ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);

            var s = Math.min(width, height) / 18;
            var cx = width / 2;
            // Center the combined ink bounds of the outer arc and bottom dot.
            var cy = 14.8125 * s;
            var spread = 42 * Math.PI / 180;
            var radii = [4.25 * s, 8.05 * s, 11.9 * s];
            var isOn = root.connected && root.radioEnabled;
            var strength = Math.max(0, Math.min(100, root.signalStrength));
            var levels = strength >= 67 ? 3 : (strength >= 34 ? 2 : 1);
            var strong = isOn ? root.color : root.alphaColor(root.color, 0.3);
            var faint = isOn ? root.alphaColor(root.color, 0.22) : strong;

            ctx.lineWidth = 1.75 * s;
            ctx.lineCap = "round";

            for (var i = 0; i < radii.length; i++) {
                ctx.beginPath();
                ctx.strokeStyle = isOn && i < levels ? root.color : faint;
                ctx.arc(cx, cy, radii[i], -Math.PI / 2 - spread, -Math.PI / 2 + spread);
                ctx.stroke();
            }

            // Center dot.
            ctx.beginPath();
            ctx.fillStyle = strong;
            ctx.arc(cx, cy, 1.15 * s, 0, Math.PI * 2);
            ctx.fill();

            if (!isOn) {
                ctx.beginPath();
                ctx.strokeStyle = root.alphaColor(root.color, 0.3);
                ctx.moveTo(2.5 * s, 2.5 * s);
                ctx.lineTo(15.5 * s, 15.5 * s);
                ctx.stroke();
            }
        }
    }

    onSignalStrengthChanged: canvas.requestPaint()
    onConnectedChanged: canvas.requestPaint()
    onRadioEnabledChanged: canvas.requestPaint()
    onColorChanged: canvas.requestPaint()
    onSizeChanged: canvas.requestPaint()
}
