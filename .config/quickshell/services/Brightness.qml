pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool available: false
    property string device: ""
    property int percent: 0
    property string error: ""

    property int pendingPercent: -1
    property bool settling: false

    readonly property string icon: percent >= 66 ? "brightness_high" : (percent >= 33 ? "brightness_medium" : "brightness_low")

    readonly property string tooltipText: available ? "Brightness · " + percent + "%" : "Brightness unavailable"

    function clamp(value, lo, hi) {
        return Math.max(lo, Math.min(hi, value));
    }

    function apply(line) {
        var parts = line.split("|");
        var dev = parts[0] || "";

        root.device = dev;
        root.available = dev !== "";

        var pct = parseInt(parts[1], 10);
        if (!isNaN(pct) && !root.settling)
            root.percent = root.clamp(pct, 0, 100);
    }

    function setPercent(value) {
        if (!root.available)
            return;

        root.pendingPercent = root.clamp(Math.round(value), 1, 100);
        root.percent = root.pendingPercent;
        root.settling = true;

        settleTimer.restart();
        commitTimer.restart();
    }

    function step(delta) {
        if (!root.available || delta === 0)
            return;

        var target;

        if (delta > 0)
            target = root.percent < 5 ? root.percent + 1 : root.percent + 5;
        else
            target = root.percent <= 5 ? root.percent - 1 : root.percent - 5;

        root.setPercent(target);
    }

    // Sysfs owns detection/reads; brightnessctl owns writes.
    // Cache max_brightness per device, sleep via a self-pipe (no per-tick
    // fork), and only emit when the value actually changes.
    readonly property string script: [
        'BL=""',
        'MAX=1',
        'LAST=""',
        'exec {sleeper}<> <(:)',
        'detect_backlight() {',
        '  BL=""',
        '  MAX=1',
        '  for d in /sys/class/backlight/*; do',
        '    [ -e "$d" ] || continue',
        '    case "${d##*/}" in',
        '      intel_backlight|amdgpu_bl*|nvidia_*) BL=${d##*/}; break ;;',
        '    esac',
        '  done',
        '  if [ -z "$BL" ]; then',
        '    for d in /sys/class/backlight/*; do',
        '      [ -e "$d" ] || continue',
        '      BL=${d##*/}',
        '      break',
        '    done',
        '  fi',
        '  if [ -n "$BL" ]; then',
        '    M=1',
        '    read -r M < "/sys/class/backlight/$BL/max_brightness" 2>/dev/null || true',
        '    [ "${M:-0}" -gt 0 ] 2>/dev/null && MAX=$M',
        '  fi',
        '}',
        'detect_backlight',
        'while :; do',
        '  if [ -z "$BL" ] || [ ! -e "/sys/class/backlight/$BL" ]; then',
        '    detect_backlight',
        '    LAST=""',
        '  fi',
        '  if [ -n "$BL" ] && read -r RAW < "/sys/class/backlight/$BL/brightness" 2>/dev/null; then',
        '    RAW=${RAW:-0}',
        '    LINE="$BL|$(( (RAW * 100 + MAX / 2) / MAX ))"',
        '  else',
        '    LINE="|0"',
        '  fi',
        '  if [ "$LINE" != "$LAST" ]; then',
        '    LAST=$LINE',
        '    echo "$LINE"',
        '  fi',
        '  read -t 0.2 -u "$sleeper" || true',
        'done'
    ].join("\n")

    Process {
        id: monitor
        command: ["bash", "-c", root.script]
        running: true

        stdout: SplitParser {
            onRead: function (line) {
                root.apply(line);
            }
        }

        stderr: SplitParser {
            onRead: function (line) {
                root.error = line;
            }
        }

        onExited: function (exitCode) {
            monitorRestart.restart();
        }
    }

    Timer {
        id: monitorRestart
        interval: 2000
        repeat: false
        onTriggered: monitor.running = true
    }

    Timer {
        id: commitTimer
        interval: 50
        repeat: false

        onTriggered: {
            if (root.pendingPercent < 0 || !root.available)
                return;

            var target = root.pendingPercent;
            root.pendingPercent = -1;

            setProc.command = ["brightnessctl", "-d", root.device, "set", target + "%"];
            setProc.running = false;
            setProc.running = true;
        }
    }

    Process {
        id: setProc

        stderr: SplitParser {
            onRead: function (line) {
                root.error = line;
            }
        }

        onExited: function (exitCode) {
            root.error = exitCode === 0 ? "" : "brightnessctl exited with code " + exitCode;
        }
    }

    Timer {
        id: settleTimer
        interval: 400
        repeat: false
        onTriggered: root.settling = false
    }
}
