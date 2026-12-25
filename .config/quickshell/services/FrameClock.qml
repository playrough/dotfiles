pragma Singleton

import QtQuick
import Quickshell

// Shared ~20 fps tick for bar animations that would otherwise each drive
// their own repaint timers. Batching them into one tick keeps continuous
// visuals (cava bars, scrolling media title, charging shimmer) at a single
// repaint per tick instead of stacking their frame rates. 20 fps is plenty
// for a three-bar equalizer and scrolling title while cutting render CPU.
Singleton {
    id: root

    signal tick(double now)

    property int interval: 34

    Timer {
        interval: root.interval
        repeat: true
        running: Media.playing
        onTriggered: root.tick(Date.now())
    }
}
