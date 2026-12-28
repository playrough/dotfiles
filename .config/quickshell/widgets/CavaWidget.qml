import QtQuick
import Quickshell
import Quickshell.Io
import qs.theme
import qs.components
import qs.services

BarWidget {
    id: root

    // qsbar compact equalizer: three rounded bars.
    property int bands: 3
    property int framerate: 30
    property bool active: true
    property bool decaying: false
    property bool primed: false
    property int warmupMs: 450

    // Different response speed per bar, similar to qsbar's three rhythms.
    // Tuned for 20 fps so the feel matches the old 60 fps coefficients.
    property var smoothing: [0.49, 0.35, 0.26]
    property var levels: []
    property var pendingLevels: null

    // Static qsbar-style idle shape while no player is playing.
    readonly property var idleLevels: [0.8, 0.5, 0.2]

    padding: 8
    contentSpacing: 0
    tip: "Cava · Audio visualizer"

    onActivated: if (root.bar)
        root.bar.togglePanel("media", root)

    function resetLevels() {
        levels = idleLevels;
    }

    Component.onCompleted: resetLevels()

    onActiveChanged: {
        primed = false;
        pendingLevels = null;
        warmupTimer.stop();

        if (active)
            decaying = false;
        else
            decaying = true;
    }

    // Commit cava samples on the shared FrameClock tick so the scrolling
    // title, equalizer and charging shimmer update in one bar repaint per frame.
    Connections {
        target: FrameClock

        function onTick(now) {
            if (root.visible && root.active && root.pendingLevels !== null) {
                root.levels = root.pendingLevels;
                root.pendingLevels = null;
            }
        }
    }

    onVisibleChanged: {
        if (!visible) {
            resetLevels();
            decaying = false;
            primed = false;
            warmupTimer.stop();
        }
    }

    onBandsChanged: resetLevels()
    onLevelsChanged: if (canvas)
        canvas.requestPaint()
    onContentColorChanged: if (canvas)
        canvas.requestPaint()

    Canvas {
        id: canvas
        width: 16
        height: 14
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -2
        antialiasing: true

        onPaint: {
            var ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);

            var bw = 3;
            var gap = 2;
            var totalW = root.bands * bw + (root.bands - 1) * gap;
            var startX = (width - totalW) / 2;
            var maxH = height;
            var r = bw / 2;

            ctx.fillStyle = root.contentColor;

            for (var i = 0; i < root.bands; i++) {
                var level = root.levels && root.levels[i] !== undefined ? Math.max(0, Math.min(1, root.levels[i])) : 0;
                var bh = Math.max(r * 2, level * maxH);
                var x = startX + i * (bw + gap);
                var y = height - bh;

                ctx.beginPath();
                ctx.moveTo(x + r, y);
                ctx.lineTo(x + bw - r, y);
                ctx.arcTo(x + bw, y, x + bw, y + r, r);
                ctx.lineTo(x + bw, y + bh - r);
                ctx.arcTo(x + bw, y + bh, x + bw - r, y + bh, r);
                ctx.lineTo(x + r, y + bh);
                ctx.arcTo(x, y + bh, x, y + bh - r, r);
                ctx.lineTo(x, y + r);
                ctx.arcTo(x, y, x + r, y, r);
                ctx.closePath();
                ctx.fill();
            }
        }
    }

    Process {
        id: cavaProcess

        property bool retrying: false
        property int failures: 0

        running: root.visible && root.active && !cavaProcess.retrying

        command: ["bash", "-c", "command -v cava >/dev/null 2>&1 || exit 0; " + "exec cava -p <(printf '%s\\n' " + "'[general]' 'bars = " + root.bands + "' 'framerate = " + root.framerate + "' 'autosens = 1' 'sleep_timer = 0' " + "'[input]' 'method = pipewire' 'source = auto' 'channels = 1' " + "'[output]' 'method = raw' 'raw_target = /dev/stdout' 'data_format = ascii' 'ascii_max_range = 100' " + "'[smoothing]' 'monstercat = 0' 'waves = 0' 'noise_reduction = 20')"]

        stdout: SplitParser {
            splitMarker: "\n"

            onRead: function (line) {
                if (!root.active)
                    return;

                cavaProcess.failures = 0;

                // Ignore cava's startup ramp (zeros / low values). Hold the
                // idle shape, then blend straight from it into real levels.
                if (!root.primed) {
                    if (!warmupTimer.running)
                        warmupTimer.start();
                    return;
                }

                var parts = line.split(";");
                var out = [];

                for (var i = 0; i < root.bands; i++) {
                    var v = parseInt(parts[i], 10);
                    var target = isNaN(v) ? 0 : Math.max(0, Math.min(1, v / 100));
                    var current = root.levels && root.levels[i] !== undefined ? root.levels[i] : 0;
                    var k = root.smoothing && root.smoothing[i] !== undefined ? root.smoothing[i] : 0.15;

                    out.push(current + (target - current) * k);
                }

                root.pendingLevels = out;
            }
        }

        onExited: {
            root.primed = false;
            warmupTimer.stop();

            if (!root.active || !root.visible || cavaProcess.failures >= 3)
                return;

            cavaProcess.failures += 1;
            cavaProcess.retrying = true;
            restartTimer.restart();
        }
    }

    // Cava's capture/filter startup ramp; ignore those frames.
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

    // Ease into the idle shape when playback stops.
    Timer {
        id: decayTimer
        interval: 50
        repeat: true
        running: root.visible && root.decaying

        onTriggered: {
            var out = [];
            var changed = false;

            for (var i = 0; i < root.bands; i++) {
                var current = root.levels && root.levels[i] !== undefined ? root.levels[i] : 0;
                var target = root.idleLevels && root.idleLevels[i] !== undefined ? root.idleLevels[i] : 0;
                var next = current + (target - current) * 0.33;

                if (Math.abs(target - next) < 0.005)
                    next = target;

                out.push(next);

                if (Math.abs(next - current) > 0.001)
                    changed = true;
            }

            if (changed)
                root.levels = out;
            else
                root.decaying = false;
        }
    }
}
