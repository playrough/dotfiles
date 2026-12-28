import QtQuick
import Quickshell
import Quickshell.Io
import qs.theme

// Mirrored cava spectrum used by the Media tab. Bass sits in the centre and
// the bars fall away symmetrically to both edges, with falling peak caps and a
// soft reflection under the baseline. When playback is paused it settles into
// a gently breathing idle mound instead of going flat.
Item {
    id: root

    property int bands: 28
    property int framerate: 60
    property bool active: true
    property bool playing: false
    property color accent: Theme.accent
    property var levels: []
    property var peaks: []
    property bool primed: false
    property int warmupMs: 450
    property real baselineRatio: 0.76
    property bool reflection: true
    property bool showPeaks: true
    property real barRadius: 4

    implicitWidth: 732
    implicitHeight: 96

    function clamp(v) {
        return Math.max(0, Math.min(1, Number(v) || 0));
    }

    function rgba(c, a) {
        return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + a + ")";
    }

    function idleTarget(i, t) {
        var n = Math.max(1, root.bands - 1);
        var x = i / n;
        var mound = 0.10 + 0.17 * Math.pow(1 - x, 1.5);
        var wave = 0.035 * Math.sin(t * 1.1 + i * 0.45) + 0.018 * Math.sin(t * 0.7 - i * 0.28);
        return Math.max(0.035, mound + wave * (0.35 + 0.65 * (1 - x)));
    }

    function resetIdle() {
        var out = [];
        var pk = [];
        for (var i = 0; i < root.bands; i++) {
            out.push(root.idleTarget(i, 0));
            pk.push(0);
        }
        root.levels = out;
        root.peaks = pk;
    }

    function roundedRect(ctx, x, y, w, h, r) {
        r = Math.max(0, Math.min(r, w / 2, h / 2));
        ctx.beginPath();
        ctx.moveTo(x + r, y);
        ctx.arcTo(x + w, y, x + w, y + h, r);
        ctx.arcTo(x + w, y + h, x, y + h, r);
        ctx.arcTo(x, y + h, x, y, r);
        ctx.arcTo(x, y, x + w, y, r);
        ctx.closePath();
    }

    Component.onCompleted: root.resetIdle()

    onBandsChanged: root.resetIdle()
    onActiveChanged: {
        root.primed = false;
        warmupTimer.stop();

        if (!root.active)
            root.resetIdle();
    }
    onLevelsChanged: canvas.requestPaint()
    onPeaksChanged: canvas.requestPaint()
    onAccentChanged: canvas.requestPaint()

    // Gentle idle animation while nothing is playing.
    Timer {
        id: idleTimer

        interval: 50
        repeat: true
        triggeredOnStart: true
        running: root.active && !root.playing

        onTriggered: {
            var t = Date.now() / 1000;
            var out = [];
            var pk = [];

            for (var i = 0; i < root.bands; i++) {
                var target = root.idleTarget(i, t);
                var cur = root.levels && root.levels[i] !== undefined ? root.levels[i] : target;
                var next = cur + (target - cur) * 0.20;
                out.push(next);

                var peak = root.peaks && root.peaks[i] !== undefined ? root.peaks[i] : 0;
                pk.push(Math.max(next, peak - 0.03));
            }

            root.levels = out;
            root.peaks = pk;
        }
    }

    Canvas {
        id: canvas

        anchors.fill: parent
        antialiasing: true

        onPaint: {
            var ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);

            var n = root.bands;
            if (n <= 0)
                return;

            var total = n * 2;
            var padX = 1;
            var gap = Math.max(1.5, Math.min(2.5, width / (total * 7)));
            var bw = (width - padX * 2 - gap * (total - 1)) / total;
            if (bw <= 0)
                return;

            var radius = Math.min(bw / 2, root.barRadius);
            var baseY = Math.round(height * Math.max(0, Math.min(1, root.baselineRatio)));
            var maxH = baseY - 7;
            var reflH = root.reflection ? Math.max(0, height - baseY - 4) : 0;

            // Baseline.
            ctx.fillStyle = root.rgba(root.accent, 0.10);
            ctx.fillRect(0, baseY + 0.5, width, 1);

            var grad = ctx.createLinearGradient(0, baseY - maxH, 0, baseY);
            grad.addColorStop(0, root.rgba(root.accent, 0.98));
            grad.addColorStop(0.45, root.rgba(root.accent, 0.78));
            grad.addColorStop(1, root.rgba(root.accent, 0.20));

            var reflGrad = null;
            if (reflH > 2) {
                reflGrad = ctx.createLinearGradient(0, baseY + 2, 0, baseY + 2 + reflH);
                reflGrad.addColorStop(0, root.rgba(root.accent, 0.16));
                reflGrad.addColorStop(1, root.rgba(root.accent, 0));
            }

            for (var j = 0; j < total; j++) {
                var idx = j < n ? (n - 1 - j) : (j - n);
                var lv = root.clamp(root.levels && root.levels[idx] !== undefined ? root.levels[idx] : 0);
                var bh = Math.max(2.5, lv * maxH);
                var x = padX + j * (bw + gap);
                var y = baseY - bh;

                ctx.fillStyle = grad;
                root.roundedRect(ctx, x, y, bw, bh, radius);
                ctx.fill();

                if (reflGrad) {
                    var rh = Math.min(reflH, Math.max(1.5, bh * 0.34));
                    ctx.fillStyle = reflGrad;
                    root.roundedRect(ctx, x, baseY + 2, bw, rh, Math.min(radius, rh / 2));
                    ctx.fill();
                }

                var peak = root.showPeaks && root.peaks && root.peaks[idx] !== undefined ? root.peaks[idx] : 0;
                if (peak > 0.035) {
                    var py = Math.max(1.5, baseY - Math.max(2.5, peak * maxH) - 4);
                    ctx.fillStyle = root.rgba(root.accent, 0.95);
                    root.roundedRect(ctx, x, py, bw, 2, 1);
                    ctx.fill();
                }
            }
        }
    }

    Process {
        id: cavaProcess

        property bool retrying: false
        property int failures: 0

        running: root.active && root.playing && !cavaProcess.retrying

        command: ["bash", "-c", "command -v cava >/dev/null 2>&1 || exit 0; " + "exec cava -p <(printf '%s\\n' " + "'[general]' 'bars = " + root.bands + "' 'framerate = " + root.framerate + "' 'autosens = 1' 'sleep_timer = 0' " + "'[input]' 'method = pipewire' 'source = auto' 'channels = 1' " + "'[output]' 'method = raw' 'raw_target = /dev/stdout' 'data_format = ascii' 'ascii_max_range = 100' " + "'[smoothing]' 'monstercat = 0' 'waves = 0' 'noise_reduction = 20')"]

        stdout: SplitParser {
            splitMarker: "\n"

            onRead: function (line) {
                if (!root.active || !root.playing)
                    return;

                cavaProcess.failures = 0;

                if (!root.primed) {
                    if (!warmupTimer.running)
                        warmupTimer.start();
                    return;
                }

                var parts = line.split(";");
                var out = [];
                var pk = [];

                for (var i = 0; i < root.bands; i++) {
                    var v = parseInt(parts[i], 10);
                    var target = isNaN(v) ? 0 : Math.max(0, Math.min(1, v / 100));
                    var cur = root.levels && root.levels[i] !== undefined ? root.levels[i] : target;
                    var k = target > cur ? 0.18 : 0.06;
                    var next = cur + (target - cur) * k;
                    out.push(next);

                    var peak = root.peaks && root.peaks[i] !== undefined ? root.peaks[i] : 0;
                    pk.push(next > peak ? next : Math.max(next, peak - 0.008));
                }

                root.levels = out;
                root.peaks = pk;
            }
        }

        onExited: {
            root.primed = false;
            warmupTimer.stop();

            // Stopping because playback paused or the tab closed is normal;
            // do not count it as a cava failure.
            if (!root.active || !root.playing) {
                cavaProcess.failures = 0;
                return;
            }

            if (cavaProcess.failures >= 3)
                return;

            cavaProcess.failures += 1;
            cavaProcess.retrying = true;
            restartTimer.restart();
        }
    }

    Timer {
        id: warmupTimer

        interval: root.warmupMs
        repeat: false

        onTriggered: root.primed = true
    }

    Timer {
        id: restartTimer

        interval: 1500
        repeat: false

        onTriggered: cavaProcess.retrying = false
    }
}
