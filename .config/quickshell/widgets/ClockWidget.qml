import QtQuick
import Quickshell
import qs.theme
import qs.services
import qs.components

BarWidget {
    id: root

    // Tạm thời: thay cho Config.clock24h khi Config chưa có
    property bool clock24h: true

    readonly property date now: clock.date
    readonly property string timeText: {
        var h = root.now.getHours();
        var m = root.now.getMinutes();
        var text = (h < 10 ? "0" + h : h) + ":" + (m < 10 ? "0" + m : m);
        if (!root.clock24h) {
            var hour = h % 12;
            if (hour === 0)
                hour = 12;
            text = hour + ":" + (m < 10 ? "0" + m : m) + (h < 12 ? " AM" : " PM");
        }
        return text;
    }

    readonly property string dateText: {
        var d = root.now;
        var days = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
        return days[d.getDay()] + " " + d.getDate();
    }

    padding: 8
    contentSpacing: 10
    contentColor: Theme.accent
    tip: root.now.toLocaleDateString(Qt.locale(), Locale.LongFormat)
    onActivated: if (root.bar) root.bar.toggleCalendar()
    onSecondaryActivated: root.clock24h = !root.clock24h

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    BarTextSlot {
        id: timeLabel
        sampleText: root.clock24h ? "00:00" : "12:00 PM"
        text: root.timeText
        color: Theme.accent
        pixelSize: 14
        letterSpacing: 1
    }

    BarTextSlot {
        id: dateLabel
        sampleText: "Wed 30"
        text: root.dateText
        color: Qt.alpha(Theme.accent, 0.5)
        pixelSize: 11
        letterSpacing: 0.5
    }
}
