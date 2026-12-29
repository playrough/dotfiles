import QtQuick
import qs.theme
import qs.services
import qs.components

BarWidget {
    id: root

    tip: Perf.memUsedGiB.toFixed(1) + "/" + Perf.memTotalGiB.toFixed(0) + "G"
    onActivated: root.bar.togglePanel("memory", root)

    // rowItem.anchors.horizontalCenterOffset: -1

    Item {
        width: 18
        height: 18
        anchors.verticalCenter: parent.verticalCenter

        Canvas {
            id: ring
            anchors.fill: parent

            onPaint: {
                var ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                var cx = width / 2;
                var cy = height / 2;
                var r = width / 2 - 1.5;
                var ratio = Math.max(0, Math.min(1, Perf.memPercent / 100));
                var start = -Math.PI / 2;

                ctx.lineWidth = 1.7;
                ctx.lineCap = "round";

                ctx.beginPath();
                ctx.arc(cx, cy, r, 0, Math.PI * 2);
                ctx.strokeStyle = Qt.alpha(contentColor, 0.18);
                ctx.stroke();

                if (ratio > 0) {
                    ctx.beginPath();
                    ctx.arc(cx, cy, r, start, start + Math.PI * 2 * ratio);
                    ctx.strokeStyle = contentColor;
                    ctx.stroke();
                }
            }

            Component.onCompleted: requestPaint()
            Connections {
                target: Perf
                function onMemPercentChanged() {
                    ring.requestPaint();
                }
            }
            Connections {
                target: root
                function onContentColorChanged() {
                    ring.requestPaint();
                }
            }
        }
    }

    BarTextSlot {
        id: memText
        sampleText: "100G"
        text: String(Math.round(Perf.memUsedGiB)).padStart(2, "0") + "G"
        color: root.contentColor
        pixelSize: 14
    }
}
