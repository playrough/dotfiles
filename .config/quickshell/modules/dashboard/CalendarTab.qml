import QtQuick
import Quickshell
import qs.components
import qs.theme

Item {
    id: root

    readonly property var monthNames: ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    readonly property var weekdayNames: ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
    readonly property var weekdayShort: ["MO", "TU", "WE", "TH", "FR", "SA", "SU"]

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    property int selectedY: new Date().getFullYear()
    property int selectedM: new Date().getMonth()
    property int selectedD: new Date().getDate()
    property int viewYear: new Date().getFullYear()
    property int viewMonth: new Date().getMonth()

    property int lastTodayY: -1
    property int lastTodayM: -1
    property int lastTodayD: -1
    property int rollKey: -1

    implicitWidth: 732
    implicitHeight: 309

    readonly property int firstOffset: (new Date(root.viewYear, root.viewMonth, 1).getDay() + 6) % 7
    readonly property string monthLabel: root.monthNames[root.viewMonth].toUpperCase() + " " + root.viewYear
    readonly property bool viewingCurrentMonth: root.viewYear === clock.date.getFullYear() && root.viewMonth === clock.date.getMonth()
    readonly property bool selectedIsToday: root.selectedY === clock.date.getFullYear() && root.selectedM === clock.date.getMonth() && root.selectedD === clock.date.getDate()

    readonly property string timeText: root.pad(clock.date.getHours()) + ":" + root.pad(clock.date.getMinutes())
    readonly property string todayLong: root.weekdayNames[clock.date.getDay()] + ", " + clock.date.getDate() + " " + root.monthNames[clock.date.getMonth()] + " " + clock.date.getFullYear()

    readonly property string selectedWeekday: root.weekdayNames[new Date(root.selectedY, root.selectedM, root.selectedD).getDay()].toUpperCase()
    readonly property string selectedMonth: root.monthNames[root.selectedM]
    readonly property int selectedDayNum: root.selectedD
    readonly property int selectedYear: root.selectedY
    readonly property int selectedWeek: root.isoWeek(new Date(root.selectedY, root.selectedM, root.selectedD))
    readonly property int selectedDoy: root.dayOfYear(new Date(root.selectedY, root.selectedM, root.selectedD))
    readonly property int selectedDaysInYear: root.isLeapYear(root.selectedY) ? 366 : 365
    readonly property int fromToday: {
        var t = clock.date;
        return Math.round((Date.UTC(root.selectedY, root.selectedM, root.selectedD) - Date.UTC(t.getFullYear(), t.getMonth(), t.getDate())) / 86400000);
    }
    readonly property string fromTodayText: {
        var t = clock.date;
        var d = Math.round((Date.UTC(root.selectedY, root.selectedM, root.selectedD) - Date.UTC(t.getFullYear(), t.getMonth(), t.getDate())) / 86400000);
        if (d === 0)
            return "Today";
        if (d === 1)
            return "Tomorrow";
        if (d === -1)
            return "Yesterday";
        if (d > 0)
            return "In " + d + " days";
        return Math.abs(d) + " days ago";
    }

    function pad(n) {
        return n < 10 ? "0" + n : String(n);
    }

    function isLeapYear(y) {
        return (y % 4 === 0 && y % 100 !== 0) || y % 400 === 0;
    }

    function isoWeek(date) {
        var d = new Date(Date.UTC(date.getFullYear(), date.getMonth(), date.getDate()));
        var dayNum = d.getUTCDay() || 7;
        d.setUTCDate(d.getUTCDate() + 4 - dayNum);
        var yearStart = new Date(Date.UTC(d.getUTCFullYear(), 0, 1));
        return Math.ceil((((d - yearStart) / 86400000) + 1) / 7);
    }

    function dayOfYear(date) {
        var start = new Date(date.getFullYear(), 0, 1);
        return Math.floor((date - start) / 86400000) + 1;
    }

    function shiftMonth(delta) {
        var m = root.viewMonth + delta;
        var y = root.viewYear;
        while (m < 0) {
            m += 12;
            y -= 1;
        }
        while (m > 11) {
            m -= 12;
            y += 1;
        }
        root.viewYear = y;
        root.viewMonth = m;

        var maxDay = new Date(y, m + 1, 0).getDate();
        root.selectedY = y;
        root.selectedM = m;
        root.selectedD = Math.min(root.selectedD, maxDay);
    }

    function selectDate(date) {
        var y = date.getFullYear();
        var m = date.getMonth();
        var d = date.getDate();
        root.selectedY = y;
        root.selectedM = m;
        root.selectedD = d;
        if (root.viewYear !== y || root.viewMonth !== m) {
            root.viewYear = y;
            root.viewMonth = m;
        }
    }

    function goToday() {
        var t = clock.date;
        var y = t.getFullYear();
        var m = t.getMonth();
        var d = t.getDate();
        root.viewYear = y;
        root.viewMonth = m;
        root.selectedY = y;
        root.selectedM = m;
        root.selectedD = d;
    }

    function trackToday() {
        var t = clock.date;
        var y = t.getFullYear();
        var m = t.getMonth();
        var d = t.getDate();
        var k = y * 10000 + m * 100 + d;
        if (k === root.rollKey)
            return;

        if (root.rollKey === -1) {
            root.viewYear = y;
            root.viewMonth = m;
            root.selectedY = y;
            root.selectedM = m;
            root.selectedD = d;
        } else {
            var wasViewingOldToday = root.viewYear === root.lastTodayY && root.viewMonth === root.lastTodayM;
            var selectedWasOldToday = root.selectedY === root.lastTodayY && root.selectedM === root.lastTodayM && root.selectedD === root.lastTodayD;

            if (wasViewingOldToday) {
                root.viewYear = y;
                root.viewMonth = m;
            }
            if (selectedWasOldToday) {
                root.selectedY = y;
                root.selectedM = m;
                root.selectedD = d;
            }
        }

        root.rollKey = k;
        root.lastTodayY = y;
        root.lastTodayM = m;
        root.lastTodayD = d;
    }

    Connections {
        target: clock

        function onDateChanged() {
            root.trackToday();
        }
    }

    Component.onCompleted: root.trackToday()

    Row {
        id: row

        anchors.fill: parent
        spacing: 14

        // ── month grid ──────────────────────────────────────────────────
        Rectangle {
            id: calCard

            width: 420
            height: parent.height
            radius: 10
            color: Qt.alpha(Theme.surface, .5)
            border.width: 1
            border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)
            clip: true

            Column {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 14
                spacing: 6

                // Header: prev / month / next + today reset.
                Item {
                    width: parent.width
                    height: 24

                    Row {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        Rectangle {
                            width: 22
                            height: 22
                            radius: 6
                            color: prevArea.containsMouse ? Theme.surfaceHigh : "transparent"

                            Behavior on color {
                                ColorAnimation {
                                    duration: Theme.durHover
                                }
                            }

                            IconText {
                                anchors.centerIn: parent
                                text: "chevron_left"
                                color: prevArea.containsMouse ? Theme.accent : Theme.subtext
                                font.pixelSize: 16
                                fill: 0
                            }

                            MouseArea {
                                id: prevArea

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.shiftMonth(-1)
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.monthLabel
                            color: (!root.viewingCurrentMonth || !root.selectedIsToday) && titleArea.containsMouse ? Theme.accent : Theme.text
                            font.family: Theme.mono
                            font.pixelSize: 13
                            font.letterSpacing: 1.5
                            font.weight: Font.Medium
                            renderType: Text.NativeRendering

                            MouseArea {
                                id: titleArea

                                anchors.fill: parent
                                anchors.margins: -4
                                hoverEnabled: true
                                cursorShape: root.viewingCurrentMonth && root.selectedIsToday ? Qt.ArrowCursor : Qt.PointingHandCursor
                                onClicked: root.goToday()
                            }
                        }

                        Rectangle {
                            width: 22
                            height: 22
                            radius: 6
                            color: nextArea.containsMouse ? Theme.surfaceHigh : "transparent"

                            Behavior on color {
                                ColorAnimation {
                                    duration: Theme.durHover
                                }
                            }

                            IconText {
                                anchors.centerIn: parent
                                text: "chevron_right"
                                color: nextArea.containsMouse ? Theme.accent : Theme.subtext
                                font.pixelSize: 16
                                fill: 0
                            }

                            MouseArea {
                                id: nextArea

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.shiftMonth(1)
                            }
                        }
                    }

                    Rectangle {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: todayChipText.implicitWidth + 14
                        height: 20
                        radius: 6
                        color: todayArea.containsMouse ? Theme.surfaceHigh : "transparent"
                        border.width: 1
                        border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, todayArea.containsMouse ? 0.5 : 0.22)

                        Behavior on color {
                            ColorAnimation {
                                duration: Theme.durHover
                            }
                        }

                        Text {
                            id: todayChipText

                            anchors.centerIn: parent
                            text: "TODAY"
                            color: todayArea.containsMouse ? Theme.accent : Theme.subtext
                            font.family: Theme.mono
                            font.pixelSize: 9
                            font.letterSpacing: 1
                            renderType: Text.NativeRendering
                        }

                        MouseArea {
                            id: todayArea

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.goToday()
                        }
                    }
                }

                // Weekday labels (Monday first).
                Row {
                    width: parent.width

                    Repeater {
                        model: root.weekdayShort

                        delegate: Item {
                            required property string modelData
                            required property int index

                            width: parent.width / 7
                            height: 16

                            Text {
                                anchors.centerIn: parent
                                text: modelData
                                color: index >= 5 ? Theme.accent : Theme.subtext
                                opacity: index >= 5 ? 0.85 : 1
                                font.family: Theme.mono
                                font.pixelSize: 9
                                font.letterSpacing: 1
                                renderType: Text.NativeRendering
                            }
                        }
                    }
                }

                // 6 × 7 day grid, always six rows so the panel height stays put.
                Grid {
                    id: dayGrid

                    width: parent.width
                    columns: 7
                    rowSpacing: 1
                    columnSpacing: 0

                    Repeater {
                        model: 42

                        delegate: Item {
                            id: cell

                            required property int index
                            readonly property date cellDate: new Date(root.viewYear, root.viewMonth, index - root.firstOffset + 1)
                            readonly property int cellY: cellDate.getFullYear()
                            readonly property int cellM: cellDate.getMonth()
                            readonly property int cellD: cellDate.getDate()
                            readonly property bool inMonth: cellM === root.viewMonth && cellY === root.viewYear
                            readonly property bool isToday: cellY === clock.date.getFullYear() && cellM === clock.date.getMonth() && cellD === clock.date.getDate()
                            readonly property bool isSelected: cellY === root.selectedY && cellM === root.selectedM && cellD === root.selectedD
                            readonly property bool isWeekend: cellDate.getDay() === 0 || cellDate.getDay() === 6

                            width: dayGrid.width / 7
                            height: 36

                            Rectangle {
                                id: dayBg

                                anchors.centerIn: parent
                                width: 32
                                height: 32
                                radius: 16
                                color: {
                                    if (cell.isToday)
                                        return Theme.accent;
                                    if (cell.isSelected)
                                        return Qt.alpha(Theme.accent, 0.12);
                                    if (cellMouse.containsMouse)
                                        return "transparent";
                                    return "transparent";
                                }
                                border.width: cell.isSelected && !cell.isToday ? 1 : 0
                                border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.7)

                                // Hover overlay: chỉ animate opacity, không animate color
                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: dayBg.border.width
                                    radius: dayBg.radius - dayBg.border.width
                                    color: Qt.alpha(Theme.accent, .1)
                                    opacity: cellMouse.containsMouse && !cell.isToday ? 1 : 0

                                    Behavior on opacity {
                                        NumberAnimation {
                                            duration: Theme.durHover
                                            easing.type: Theme.easeOut
                                        }
                                    }
                                }
                            }

                            Text {
                                anchors.centerIn: parent
                                text: cell.cellDate.getDate()
                                color: {
                                    if (cell.isToday)
                                        return Theme.onAccent;
                                    if (!cell.inMonth)
                                        return Theme.subtext;
                                    if (cell.isSelected || cell.isWeekend)
                                        return Theme.accent;
                                    return Theme.text;
                                }
                                opacity: cell.inMonth ? 1.0 : 0.35
                                font.family: Theme.mono
                                font.pixelSize: 13
                                font.weight: cell.isToday || cell.isSelected ? Font.Medium : Font.Normal
                                renderType: Text.NativeRendering
                            }

                            MouseArea {
                                id: cellMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectDate(cell.cellDate)
                            }
                        }
                    }
                }
            }
        }

        // ── clock + selected day details ────────────────────────────────
        Rectangle {
            id: infoCard

            width: root.width - calCard.width - row.spacing
            height: parent.height
            radius: 10
            color: Qt.alpha(Theme.surface, .5)
            border.width: 1
            border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)
            clip: true

            Column {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 14
                spacing: 0

                // Live clock.
                Text {
                    text: "NOW"
                    color: Theme.subtext
                    font.family: Theme.mono
                    font.pixelSize: 10
                    font.letterSpacing: 1
                    renderType: Text.NativeRendering
                }

                Item {
                    width: 1
                    height: 2
                }

                Text {
                    text: root.timeText
                    color: Theme.accent
                    font.family: Theme.mono
                    font.pixelSize: 30
                    font.weight: Font.Medium
                    renderType: Text.NativeRendering
                }

                Text {
                    width: parent.width
                    text: root.todayLong
                    color: Theme.subtext
                    font.family: Theme.mono
                    font.pixelSize: 11
                    elide: Text.ElideRight
                    renderType: Text.NativeRendering
                }

                Item {
                    width: 1
                    height: 10
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
                }

                Item {
                    width: 1
                    height: 10
                }

                // Selected day header.
                Item {
                    width: parent.width
                    height: 14

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "SELECTED"
                        color: Theme.subtext
                        font.family: Theme.mono
                        font.pixelSize: 10
                        font.letterSpacing: 1
                        renderType: Text.NativeRendering
                    }

                    Rectangle {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        visible: root.selectedIsToday
                        width: selectedBadge.implicitWidth + 12
                        height: 16
                        radius: 4
                        color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                        border.width: 1
                        border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.4)

                        Text {
                            id: selectedBadge

                            anchors.centerIn: parent
                            text: "TODAY"
                            color: Theme.accent
                            font.family: Theme.mono
                            font.pixelSize: 9
                            font.letterSpacing: 1
                            renderType: Text.NativeRendering
                        }
                    }
                }

                Item {
                    width: 1
                    height: 6
                }

                Text {
                    text: root.selectedWeekday
                    color: Theme.accent
                    font.family: Theme.mono
                    font.pixelSize: 11
                    font.letterSpacing: 1.5
                    renderType: Text.NativeRendering
                }

                Item {
                    width: 1
                    height: 2
                }

                Item {
                    width: parent.width
                    height: 48

                    Text {
                        id: bigDay

                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.selectedDayNum
                        color: Theme.text
                        font.family: Theme.mono
                        font.pixelSize: 36
                        renderType: Text.NativeRendering
                    }

                    Column {
                        anchors.left: bigDay.right
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            text: root.selectedMonth.toUpperCase()
                            color: Theme.text
                            font.family: Theme.mono
                            font.pixelSize: 12
                            font.letterSpacing: 1
                            renderType: Text.NativeRendering
                        }

                        Text {
                            text: String(root.selectedYear)
                            color: Theme.subtext
                            font.family: Theme.mono
                            font.pixelSize: 11
                            renderType: Text.NativeRendering
                        }
                    }
                }

                Item {
                    width: 1
                    height: 8
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
                }

                Item {
                    width: 1
                    height: 8
                }

                // Selected date facts.
                Column {
                    width: parent.width
                    spacing: 3

                    Item {
                        width: parent.width
                        height: 18

                        Text {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            text: "WEEK"
                            color: Theme.subtext
                            font.family: Theme.mono
                            font.pixelSize: 10
                            font.letterSpacing: 0.8
                            renderType: Text.NativeRendering
                        }

                        Text {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: "W" + root.selectedWeek
                            color: Theme.text
                            font.family: Theme.mono
                            font.pixelSize: 11
                            renderType: Text.NativeRendering
                        }
                    }

                    Item {
                        width: parent.width
                        height: 18

                        Text {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            text: "DAY OF YEAR"
                            color: Theme.subtext
                            font.family: Theme.mono
                            font.pixelSize: 10
                            font.letterSpacing: 0.8
                            renderType: Text.NativeRendering
                        }

                        Text {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.selectedDoy + " / " + root.selectedDaysInYear
                            color: Theme.text
                            font.family: Theme.mono
                            font.pixelSize: 11
                            renderType: Text.NativeRendering
                        }
                    }

                    Item {
                        width: parent.width
                        height: 18

                        Text {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            text: "LEFT IN YEAR"
                            color: Theme.subtext
                            font.family: Theme.mono
                            font.pixelSize: 10
                            font.letterSpacing: 0.8
                            renderType: Text.NativeRendering
                        }

                        Text {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: (root.selectedDaysInYear - root.selectedDoy) + " days"
                            color: Theme.text
                            font.family: Theme.mono
                            font.pixelSize: 11
                            renderType: Text.NativeRendering
                        }
                    }

                    Item {
                        width: parent.width
                        height: 18

                        Text {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            text: "FROM TODAY"
                            color: Theme.subtext
                            font.family: Theme.mono
                            font.pixelSize: 10
                            font.letterSpacing: 0.8
                            renderType: Text.NativeRendering
                        }

                        Text {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.fromTodayText
                            color: Theme.text
                            font.family: Theme.mono
                            font.pixelSize: 11
                            renderType: Text.NativeRendering
                        }
                    }
                }
            }
        }
    }
}
