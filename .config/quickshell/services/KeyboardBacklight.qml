pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool available: false
    property string device: ""
    property int percent: 0

    function apply(line) {
        var parts = String(line || "").split("|");
        var dev = parts[0] || "";

        root.device = dev;
        root.available = dev.length > 0;

        var pct = parseInt(parts[1], 10);
        root.percent = !isNaN(pct) ? Math.max(0, Math.min(100, pct)) : 0;
    }

    // Sysfs owns detection/reads. Reading the Dell WMI `brightness` attribute
    // costs ~3.8 ms, so poll it at 1 Hz and use the cheap `brightness_hw_changed`
    // attribute at 5 Hz for hardware key changes. Sleep via a self-pipe so the
    // loop does not fork `sleep` every tick.
    readonly property string script: [
        'KBD=""',
        'MAX=1',
        'LAST=""',
        'HW="-"',
        'TICK=5',
        'SLOW_TICKS=5',
        'exec {sleeper}<> <(:)',
        'detect_kbd() {',
        '  KBD=""',
        '  MAX=1',
        '  LAST=""',
        '  HW="-"',
        '  TICK=5',
        '  for d in /sys/class/leds/*kbd_backlight*; do',
        '    [ -e "$d" ] || continue',
        '    KBD=${d##*/}',
        '    break',
        '  done',
        '  if [ -n "$KBD" ]; then',
        '    M=1',
        '    read -r M < "/sys/class/leds/$KBD/max_brightness" 2>/dev/null || true',
        '    [ "${M:-0}" -gt 0 ] 2>/dev/null && MAX=$M',
        '  fi',
        '}',
        'detect_kbd',
        'while :; do',
        '  if [ -z "$KBD" ] || [ ! -e "/sys/class/leds/$KBD" ]; then',
        '    detect_kbd',
        '  fi',
        '  if [ -n "$KBD" ]; then',
        '    HB="-"',
        '    read -r HB < "/sys/class/leds/$KBD/brightness_hw_changed" 2>/dev/null || HB="-"',
        '    if [ "$HB" != "$HW" ] || [ "$TICK" -ge "$SLOW_TICKS" ]; then',
        '      HW=$HB',
        '      TICK=0',
        '      RAW=0',
        '      read -r RAW < "/sys/class/leds/$KBD/brightness" 2>/dev/null || RAW=0',
        '      RAW=${RAW:-0}',
        '      LINE="$KBD|$(( (RAW * 100 + MAX / 2) / MAX ))"',
        '      if [ "$LINE" != "$LAST" ]; then',
        '        LAST=$LINE',
        '        echo "$LINE"',
        '      fi',
        '    else',
        '      TICK=$((TICK + 1))',
        '    fi',
        '  elif [ "$LAST" != "|0" ]; then',
        '    LAST="|0"',
        '    echo "|0"',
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
            onRead: function (line) {}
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
}
