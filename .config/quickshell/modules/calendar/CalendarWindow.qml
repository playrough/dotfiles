import QtQuick
import Quickshell
import qs.components
import qs.theme

// Standalone floating calendar window.
// The calendar view intentionally mirrors the dashboard Calendar tab, but it
// owns its state and UI here so floating windows stay independent from panels.
FloatingWindow {
    id: win

    property bool shown: false

    function openCalendar() {
        win.shown = true;
        focusTimer.restart();
        return true;
    }

    function closeCalendar() {
        win.shown = false;
        return true;
    }

    function toggle() {
        if (win.shown)
            win.closeCalendar();
        else
            win.openCalendar();
        return win.shown;
    }

    function moveSelected(days) {
        var d = new Date(calendar.selectedY, calendar.selectedM, calendar.selectedD + days);
        calendar.selectDate(d);
    }

    title: "Calendar"
    implicitWidth: 800
    implicitHeight: 430
    minimumSize: Qt.size(772, 420)
    color: "transparent"
    visible: win.shown

    onShownChanged: {
        if (win.shown)
            focusTimer.restart();
    }

    onClosed: win.shown = false

    Timer {
        id: focusTimer
        interval: 60
        repeat: false
        onTriggered: {
            if (win.shown)
                contentRoot.forceActiveFocus();
        }
    }

    Rectangle {
        id: surface
        anchors.fill: parent
        color: Theme.floatingBg
        clip: true

        // Warm accent wash across the header, matching the other floating windows.
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: 190
            gradient: Gradient {
                GradientStop {
                    position: 0.0
                    color: Qt.alpha(Theme.accent, 0.09)
                }
                GradientStop {
                    position: 1.0
                    color: "transparent"
                }
            }
        }

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 1
            color: Qt.alpha(Theme.accent, 0.12)
        }

        Item {
            id: contentRoot
            anchors.fill: parent
            focus: true

            Keys.onPressed: function (event) {
                if (event.isAutoRepeat)
                    return;
                if (event.key === Qt.Key_Escape) {
                    win.closeCalendar();
                    event.accepted = true;
                } else if (event.key === Qt.Key_Left) {
                    win.moveSelected(-1);
                    event.accepted = true;
                } else if (event.key === Qt.Key_Right) {
                    win.moveSelected(1);
                    event.accepted = true;
                } else if (event.key === Qt.Key_Up) {
                    win.moveSelected(-7);
                    event.accepted = true;
                } else if (event.key === Qt.Key_Down) {
                    win.moveSelected(7);
                    event.accepted = true;
                } else if (event.key === Qt.Key_PageUp) {
                    calendar.shiftMonth(-1);
                    event.accepted = true;
                } else if (event.key === Qt.Key_PageDown) {
                    calendar.shiftMonth(1);
                    event.accepted = true;
                } else if (event.key === Qt.Key_Home || event.key === Qt.Key_T) {
                    calendar.goToday();
                    event.accepted = true;
                }
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton
                onPressed: contentRoot.forceActiveFocus()
            }

            // ── Header ──────────────────────────────────────────────
            Item {
                id: header
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: 20
                anchors.rightMargin: 16
                anchors.topMargin: 14
                height: 54

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton
                    cursorShape: Qt.OpenHandCursor
                    onPressed: win.startSystemMove()
                }

                Rectangle {
                    id: headerIcon
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: 40
                    height: 40
                    radius: 11
                    color: Qt.alpha(Theme.accent, 0.13)
                    border.width: 1
                    border.color: Qt.alpha(Theme.accent, 0.32)
                    gradient: Gradient {
                        GradientStop {
                            position: 0.0
                            color: Qt.alpha(Theme.accent, 0.22)
                        }
                        GradientStop {
                            position: 1.0
                            color: Qt.alpha(Theme.accent, 0.06)
                        }
                    }

                    IconText {
                        anchors.centerIn: parent
                        text: "calendar_month"
                        font.pixelSize: 22
                        color: Theme.accent
                        fill: 0
                    }
                }

                Column {
                    anchors.left: headerIcon.right
                    anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 3

                    Row {
                        spacing: 9

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "CALENDAR"
                            color: Theme.textSoft
                            font.family: Theme.mono
                            font.pixelSize: 17
                            font.weight: Font.Medium
                            font.letterSpacing: 2.0
                            renderType: Text.NativeRendering
                        }

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: shortcutLabel.implicitWidth + 14
                            height: 18
                            radius: 9
                            color: Qt.alpha(Theme.accent, 0.10)
                            border.width: 1
                            border.color: Qt.alpha(Theme.accent, 0.22)

                            Text {
                                id: shortcutLabel
                                anchors.centerIn: parent
                                text: "MOD + ALT + C"
                                color: Qt.alpha(Theme.accent, 0.9)
                                font.family: Theme.mono
                                font.pixelSize: 9
                                font.weight: Font.Medium
                                font.letterSpacing: 0.8
                                renderType: Text.NativeRendering
                            }
                        }
                    }

                    Text {
                        text: calendar.todayLong
                        color: Qt.alpha(Theme.subtext, 0.72)
                        font.family: Theme.mono
                        font.pixelSize: 10
                        renderType: Text.NativeRendering
                    }
                }

                Rectangle {
                    id: closeButton
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 30
                    height: 30
                    radius: 8
                    color: closeMouse.containsMouse ? Qt.alpha(Theme.urgent, 0.18) : "transparent"
                    border.width: 1
                    border.color: closeMouse.containsMouse ? Qt.alpha(Theme.urgent, 0.55) : Qt.alpha(Theme.accent, 0.16)

                    Behavior on color {
                        ColorAnimation {
                            duration: Theme.durHover
                        }
                    }

                    Behavior on border.color {
                        ColorAnimation {
                            duration: Theme.durHover
                        }
                    }

                    IconText {
                        anchors.centerIn: parent
                        text: "close"
                        font.pixelSize: 16
                        color: closeMouse.containsMouse ? Theme.urgent : Theme.subtextSoft

                        Behavior on color {
                            ColorAnimation {
                                duration: Theme.durHover
                            }
                        }
                    }

                    MouseArea {
                        id: closeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.closeCalendar()
                    }
                }
            }

            // ── Calendar view (independent copy of the dashboard tab UI) ──
            Item {
                id: calendarArea
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: header.bottom
                anchors.bottom: footer.top
                anchors.leftMargin: 20
                anchors.rightMargin: 20
                anchors.topMargin: 8
                anchors.bottomMargin: 6

                Item {
                    id: calendar
                    anchors.fill: parent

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

                    readonly property int firstOffset: (new Date(calendar.viewYear, calendar.viewMonth, 1).getDay() + 6) % 7
                    readonly property string monthLabel: calendar.monthNames[calendar.viewMonth].toUpperCase() + " " + calendar.viewYear
                    readonly property bool viewingCurrentMonth: calendar.viewYear === clock.date.getFullYear() && calendar.viewMonth === clock.date.getMonth()
                    readonly property bool selectedIsToday: calendar.selectedY === clock.date.getFullYear() && calendar.selectedM === clock.date.getMonth() && calendar.selectedD === clock.date.getDate()

                    readonly property string timeText: calendar.pad(clock.date.getHours()) + ":" + calendar.pad(clock.date.getMinutes())
                    readonly property string todayLong: calendar.weekdayNames[clock.date.getDay()] + ", " + clock.date.getDate() + " " + calendar.monthNames[clock.date.getMonth()] + " " + clock.date.getFullYear()

                    readonly property string selectedWeekday: calendar.weekdayNames[new Date(calendar.selectedY, calendar.selectedM, calendar.selectedD).getDay()].toUpperCase()
                    readonly property string selectedMonth: calendar.monthNames[calendar.selectedM]
                    readonly property int selectedDayNum: calendar.selectedD
                    readonly property int selectedYear: calendar.selectedY
                    readonly property int selectedWeek: calendar.isoWeek(new Date(calendar.selectedY, calendar.selectedM, calendar.selectedD))
                    readonly property int selectedDoy: calendar.dayOfYear(new Date(calendar.selectedY, calendar.selectedM, calendar.selectedD))
                    readonly property int selectedDaysInYear: calendar.isLeapYear(calendar.selectedY) ? 366 : 365
                    readonly property string fromTodayText: {
                        var t = clock.date;
                        var d = Math.round((Date.UTC(calendar.selectedY, calendar.selectedM, calendar.selectedD) - Date.UTC(t.getFullYear(), t.getMonth(), t.getDate())) / 86400000);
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
                        var m = calendar.viewMonth + delta;
                        var y = calendar.viewYear;
                        while (m < 0) {
                            m += 12;
                            y -= 1;
                        }
                        while (m > 11) {
                            m -= 12;
                            y += 1;
                        }
                        calendar.viewYear = y;
                        calendar.viewMonth = m;

                        var maxDay = new Date(y, m + 1, 0).getDate();
                        calendar.selectedY = y;
                        calendar.selectedM = m;
                        calendar.selectedD = Math.min(calendar.selectedD, maxDay);
                    }

                    function selectDate(date) {
                        var y = date.getFullYear();
                        var m = date.getMonth();
                        var d = date.getDate();
                        calendar.selectedY = y;
                        calendar.selectedM = m;
                        calendar.selectedD = d;
                        if (calendar.viewYear !== y || calendar.viewMonth !== m) {
                            calendar.viewYear = y;
                            calendar.viewMonth = m;
                        }
                    }

                    function goToday() {
                        var t = clock.date;
                        var y = t.getFullYear();
                        var m = t.getMonth();
                        var d = t.getDate();
                        calendar.viewYear = y;
                        calendar.viewMonth = m;
                        calendar.selectedY = y;
                        calendar.selectedM = m;
                        calendar.selectedD = d;
                    }

                    function trackToday() {
                        var t = clock.date;
                        var y = t.getFullYear();
                        var m = t.getMonth();
                        var d = t.getDate();
                        var k = y * 10000 + m * 100 + d;
                        if (k === calendar.rollKey)
                            return;

                        if (calendar.rollKey === -1) {
                            calendar.viewYear = y;
                            calendar.viewMonth = m;
                            calendar.selectedY = y;
                            calendar.selectedM = m;
                            calendar.selectedD = d;
                        } else {
                            var wasViewingOldToday = calendar.viewYear === calendar.lastTodayY && calendar.viewMonth === calendar.lastTodayM;
                            var selectedWasOldToday = calendar.selectedY === calendar.lastTodayY && calendar.selectedM === calendar.lastTodayM && calendar.selectedD === calendar.lastTodayD;

                            if (wasViewingOldToday) {
                                calendar.viewYear = y;
                                calendar.viewMonth = m;
                            }
                            if (selectedWasOldToday) {
                                calendar.selectedY = y;
                                calendar.selectedM = m;
                                calendar.selectedD = d;
                            }
                        }

                        calendar.rollKey = k;
                        calendar.lastTodayY = y;
                        calendar.lastTodayM = m;
                        calendar.lastTodayD = d;
                    }

                    Connections {
                        target: clock

                        function onDateChanged() {
                            calendar.trackToday();
                        }
                    }

                    Component.onCompleted: calendar.trackToday()

                    Row {
                        id: row

                        anchors.fill: parent
                        spacing: 14

                        // ── month grid ──────────────────────────────────
                        Rectangle {
                            id: calCard

                            width: 420
                            height: parent.height
                            radius: 10
                            color: Theme.controlBg
                            border.width: 1
                            border.color: Qt.alpha(Theme.accent, 0.14)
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
                                                color: prevArea.containsMouse ? Theme.accent : Theme.subtextSoft
                                                font.pixelSize: 16
                                                fill: 0
                                            }

                                            MouseArea {
                                                id: prevArea

                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: calendar.shiftMonth(-1)
                                            }
                                        }

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: calendar.monthLabel
                                            color: (!calendar.viewingCurrentMonth || !calendar.selectedIsToday) && titleArea.containsMouse ? Theme.accent : Theme.textSoft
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
                                                cursorShape: calendar.viewingCurrentMonth && calendar.selectedIsToday ? Qt.ArrowCursor : Qt.PointingHandCursor
                                                onClicked: calendar.goToday()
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
                                                color: nextArea.containsMouse ? Theme.accent : Theme.subtextSoft
                                                font.pixelSize: 16
                                                fill: 0
                                            }

                                            MouseArea {
                                                id: nextArea

                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: calendar.shiftMonth(1)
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
                                        border.color: Qt.alpha(Theme.accent, todayArea.containsMouse ? 0.5 : 0.22)

                                        Behavior on color {
                                            ColorAnimation {
                                                duration: Theme.durHover
                                            }
                                        }

                                        Text {
                                            id: todayChipText

                                            anchors.centerIn: parent
                                            text: "TODAY"
                                            color: todayArea.containsMouse ? Theme.accent : Theme.subtextSoft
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
                                            onClicked: calendar.goToday()
                                        }
                                    }
                                }

                                // Weekday labels (Monday first).
                                Row {
                                    width: parent.width

                                    Repeater {
                                        model: calendar.weekdayShort

                                        delegate: Item {
                                            required property string modelData
                                            required property int index

                                            width: parent.width / 7
                                            height: 16

                                            Text {
                                                anchors.centerIn: parent
                                                text: modelData
                                                color: index >= 5 ? Theme.accent : Theme.subtextSoft
                                                opacity: index >= 5 ? 0.85 : 1
                                                font.family: Theme.mono
                                                font.pixelSize: 9
                                                font.letterSpacing: 1
                                                renderType: Text.NativeRendering
                                            }
                                        }
                                    }
                                }

                                // 6 × 7 day grid, always six rows so the height stays put.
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
                                            readonly property date cellDate: new Date(calendar.viewYear, calendar.viewMonth, index - calendar.firstOffset + 1)
                                            readonly property int cellY: cellDate.getFullYear()
                                            readonly property int cellM: cellDate.getMonth()
                                            readonly property int cellD: cellDate.getDate()
                                            readonly property bool inMonth: cellM === calendar.viewMonth && cellY === calendar.viewYear
                                            readonly property bool isToday: cellY === clock.date.getFullYear() && cellM === clock.date.getMonth() && cellD === clock.date.getDate()
                                            readonly property bool isSelected: cellY === calendar.selectedY && cellM === calendar.selectedM && cellD === calendar.selectedD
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
                                                    return "transparent";
                                                }
                                                border.width: cell.isSelected && !cell.isToday ? 1 : 0
                                                border.color: Qt.alpha(Theme.accent, 0.7)

                                                // Hover overlay: only animate opacity.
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
                                                        return Theme.subtextSoft;
                                                    if (cell.isSelected || cell.isWeekend)
                                                        return Theme.accent;
                                                    return Theme.textSoft;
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
                                                onClicked: calendar.selectDate(cell.cellDate)
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ── clock + selected day details ────────────────
                        Rectangle {
                            id: infoCard

                            width: calendar.width - calCard.width - row.spacing
                            height: parent.height
                            radius: 10
                            color: Theme.controlBg
                            border.width: 1
                            border.color: Qt.alpha(Theme.accent, 0.14)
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
                                    color: Theme.subtextSoft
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
                                    text: calendar.timeText
                                    color: Theme.accent
                                    font.family: Theme.mono
                                    font.pixelSize: 30
                                    font.weight: Font.Medium
                                    renderType: Text.NativeRendering
                                }

                                Text {
                                    width: parent.width
                                    text: calendar.todayLong
                                    color: Theme.subtextSoft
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
                                    color: Qt.alpha(Theme.accent, 0.18)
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
                                        color: Theme.subtextSoft
                                        font.family: Theme.mono
                                        font.pixelSize: 10
                                        font.letterSpacing: 1
                                        renderType: Text.NativeRendering
                                    }

                                    Rectangle {
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        visible: calendar.selectedIsToday
                                        width: selectedBadge.implicitWidth + 12
                                        height: 16
                                        radius: 4
                                        color: Qt.alpha(Theme.accent, 0.16)
                                        border.width: 1
                                        border.color: Qt.alpha(Theme.accent, 0.4)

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
                                    text: calendar.selectedWeekday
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
                                        text: calendar.selectedDayNum
                                        color: Theme.textSoft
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
                                            text: calendar.selectedMonth.toUpperCase()
                                            color: Theme.textSoft
                                            font.family: Theme.mono
                                            font.pixelSize: 12
                                            font.letterSpacing: 1
                                            renderType: Text.NativeRendering
                                        }

                                        Text {
                                            text: String(calendar.selectedYear)
                                            color: Theme.subtextSoft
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
                                    color: Qt.alpha(Theme.accent, 0.18)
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
                                            color: Theme.subtextSoft
                                            font.family: Theme.mono
                                            font.pixelSize: 10
                                            font.letterSpacing: 0.8
                                            renderType: Text.NativeRendering
                                        }

                                        Text {
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "W" + calendar.selectedWeek
                                            color: Theme.textSoft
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
                                            color: Theme.subtextSoft
                                            font.family: Theme.mono
                                            font.pixelSize: 10
                                            font.letterSpacing: 0.8
                                            renderType: Text.NativeRendering
                                        }

                                        Text {
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: calendar.selectedDoy + " / " + calendar.selectedDaysInYear
                                            color: Theme.textSoft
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
                                            color: Theme.subtextSoft
                                            font.family: Theme.mono
                                            font.pixelSize: 10
                                            font.letterSpacing: 0.8
                                            renderType: Text.NativeRendering
                                        }

                                        Text {
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: (calendar.selectedDaysInYear - calendar.selectedDoy) + " days"
                                            color: Theme.textSoft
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
                                            color: Theme.subtextSoft
                                            font.family: Theme.mono
                                            font.pixelSize: 10
                                            font.letterSpacing: 0.8
                                            renderType: Text.NativeRendering
                                        }

                                        Text {
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: calendar.fromTodayText
                                            color: Theme.textSoft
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
            }

            // ── Footer hints ────────────────────────────────────────
            Item {
                id: footer
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.leftMargin: 20
                anchors.rightMargin: 16
                anchors.bottomMargin: 10
                height: 18

                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 1
                    color: Qt.alpha(Theme.accent, 0.10)
                }

                Text {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.topMargin: 5
                    text: "← → ↑ ↓ day · PgUp PgDn month · T today · Esc close"
                    color: Qt.alpha(Theme.subtext, 0.58)
                    font.family: Theme.mono
                    font.pixelSize: 9
                    renderType: Text.NativeRendering
                }
            }
        }
    }
}
