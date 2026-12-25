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
    onActivated: root.bar.togglePanel("clock", root)
    onSecondaryActivated: root.clock24h = !root.clock24h

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    UiText {
        anchors.verticalCenter: parent.verticalCenter
        text: root.timeText
        color: Theme.accent
        font.pixelSize: 14
        font.letterSpacing: 1
    }

    UiText {
        anchors.verticalCenter: parent.verticalCenter
        text: root.dateText
        color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.5)
        font.family: Theme.mono
        font.pixelSize: 11
        font.letterSpacing: 0.5
    }
}
