pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool capsLock: false
    property bool numLock: false

    function apply(line) {
        var parts = String(line || "").split("|");
        var caps = parts[0] === "1";
        var num = parts[1] === "1";

        if (root.capsLock !== caps)
            root.capsLock = caps;
        if (root.numLock !== num)
            root.numLock = num;
    }

    // The kernel mirrors Caps/Num Lock state on the keyboard LEDs. Poll them
    // at 4 Hz, emit only on change, and sleep through a self-pipe so the loop
    // does not fork `sleep` every tick.
    readonly property string script: [
        'exec {sleeper}<> <(:)',
        'LAST=""',
        'detect() {',
        '  CAPS=()',
        '  NUM=()',
        '  for d in /sys/class/leds/*::capslock; do',
        '    [ -e "$d/brightness" ] || continue',
        '    CAPS+=("$d/brightness")',
        '  done',
        '  for d in /sys/class/leds/*::numlock; do',
        '    [ -e "$d/brightness" ] || continue',
        '    NUM+=("$d/brightness")',
        '  done',
        '}',
        'detect',
        'while :; do',
        '  if [ ${#CAPS[@]} -eq 0 ] && [ ${#NUM[@]} -eq 0 ]; then',
        '    detect',
        '  fi',
        '  caps=0',
        '  for f in "${CAPS[@]}"; do',
        '    v=0',
        '    read -r v < "$f" 2>/dev/null || true',
        '    [ "${v:-0}" != "0" ] && { caps=1; break; }',
        '  done',
        '  num=0',
        '  for f in "${NUM[@]}"; do',
        '    v=0',
        '    read -r v < "$f" 2>/dev/null || true',
        '    [ "${v:-0}" != "0" ] && { num=1; break; }',
        '  done',
        '  LINE="$caps|$num"',
        '  if [ "$LINE" != "$LAST" ]; then',
        '    LAST=$LINE',
        '    echo "$LINE"',
        '  fi',
        '  read -t 0.3 -u "$sleeper" || true',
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
