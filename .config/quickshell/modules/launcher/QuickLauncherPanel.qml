import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.services
import qs.components
import qs.theme

// QuickShellUA-style application launcher.
// Replaces LauncherPanel as the active launcher while keeping the old file
// intact. The panel controller / IPC interface remains the same.
PanelWindow {
    id: win

    property var barWindow: null
    property bool open: false
    property bool centered: false
    property string query: ""
    property string category: "all"
    property int selectedRow: -1
    property string statusMessage: ""

    readonly property var results: {
        var rev = Launcher.rev;
        return Launcher.filtered(win.query, win.category);
    }
    readonly property int resultCount: win.results.length

    readonly property var categoryChips: {
        var rev = Launcher.rev;
        var counts = Launcher.groupCounts || ({});
        var out = [];
        var src = Launcher.groups;
        for (var i = 0; i < src.length; i++) {
            var g = src[i];
            if (g.id === "all" || (counts && counts[g.id] > 0)) {
                out.push({
                    id: g.id,
                    label: g.label,
                    count: counts && counts[g.id] ? counts[g.id] : 0
                });
            }
        }
        return out;
    }

    readonly property var rows: {
        var rev = Launcher.rev;
        var list = win.results;
        var q = win.query.trim();

        if (!Launcher.ready) {
            return [
                {
                    kind: "hint",
                    glyph: "hourglass_top",
                    title: "Loading applications…",
                    subtitle: "Reading installed desktop entries"
                }
            ];
        }

        if (list.length === 0) {
            var subtitle = "Nothing in this category";
            if (q.length > 0)
                subtitle = "No results for \"" + q + "\"";
            else if (Launcher.apps.length === 0)
                subtitle = "No desktop applications were found";
            return [
                {
                    kind: "hint",
                    glyph: "search_off",
                    title: "No applications found",
                    subtitle: subtitle
                }
            ];
        }

        var out = [
            {
                kind: "header",
                title: win.headerTitle(win.category),
                count: list.length
            }
        ];
        for (var i = 0; i < list.length; i++) {
            var app = list[i];
            out.push({
                kind: "item",
                app: app,
                title: app.name,
                subtitle: Launcher.subtitle(app),
                iconSource: Launcher.iconSource(app),
                runInTerminal: app.runInTerminal === true
            });
        }
        return out;
    }

    readonly property int rowsHeight: {
        var total = 0;
        for (var i = 0; i < rows.length; ++i) {
            var kind = rows[i].kind;
            total += kind === "header" ? 28 : (kind === "hint" ? 74 : 50);
            if (i > 0)
                total += 1;
        }
        return total;
    }

    readonly property int cardMaxHeight: Math.min(460, Math.max(300, win.height - 140))
    readonly property int cardMinHeight: 228
    readonly property int listMaxHeight: Math.max(84, win.cardMaxHeight - 160)
    readonly property int listMinHeight: 84
    readonly property int listHeight: Math.max(win.listMinHeight, Math.min(win.listMaxHeight, win.rowsHeight))

    readonly property string footerHint: "ESC close · TAB category · CTRL+J/K move · ENTER launch"

    property real reveal: win.open ? 1 : 0

    property bool closeInstant: false

    function categoryLabel(id) {
        for (var i = 0; i < Launcher.groups.length; ++i) {
            if (Launcher.groups[i].id === id)
                return Launcher.groups[i].label;
        }
        return String(id || "").toUpperCase();
    }

    function headerTitle(id) {
        return id === "all" ? "APPLICATIONS" : win.categoryLabel(id);
    }

    function firstSelectable() {
        for (var i = 0; i < win.rows.length; ++i) {
            if (win.rows[i].kind === "item")
                return i;
        }
        return -1;
    }

    function ensureVisible() {
        if (!resultList || win.selectedRow < 0)
            return;
        resultList.positionViewAtIndex(win.selectedRow, ListView.Contain);
    }

    function resetSelection() {
        win.selectedRow = win.firstSelectable();
        if (resultList)
            resultList.positionViewAtBeginning();
    }

    function moveSelection(delta) {
        var itemRows = [];
        for (var i = 0; i < win.rows.length; ++i) {
            if (win.rows[i].kind === "item")
                itemRows.push(i);
        }
        if (itemRows.length === 0)
            return;

        var pos = itemRows.indexOf(win.selectedRow);
        if (pos < 0)
            pos = delta > 0 ? -1 : itemRows.length;
        var target = Math.max(0, Math.min(itemRows.length - 1, pos + delta));
        win.selectedRow = itemRows[target];
        win.ensureVisible();
    }

    function selectEdge(last) {
        if (last) {
            for (var i = win.rows.length - 1; i >= 0; --i) {
                if (win.rows[i].kind === "item") {
                    win.selectedRow = i;
                    win.ensureVisible();
                    return;
                }
            }
        } else {
            var first = win.firstSelectable();
            if (first >= 0) {
                win.selectedRow = first;
                win.ensureVisible();
            }
        }
    }

    function selectedItem() {
        if (win.selectedRow < 0 || win.selectedRow >= win.rows.length)
            return null;
        var row = win.rows[win.selectedRow];
        return row && row.kind === "item" ? row : null;
    }

    function activateIndex(index) {
        if (index < 0 || index >= win.rows.length)
            return;
        var row = win.rows[index];
        if (!row || row.kind !== "item")
            return;
        win.launchApp(row.app);
    }

    function launchCurrent() {
        var row = win.selectedItem();
        if (!row) {
            var first = win.firstSelectable();
            if (first < 0)
                return;
            row = win.rows[first];
        }
        if (row && row.kind === "item")
            win.launchApp(row.app);
    }

    function launchApp(app) {
        if (!app)
            return;
        var ok = Launcher.launch(app);
        if (ok === false) {
            win.showStatus("Could not launch " + String(app.name || "application"));
            return;
        }
        win.close();
    }

    function showStatus(text) {
        win.statusMessage = String(text || "");
        if (win.statusMessage.length > 0)
            statusTimer.restart();
        else
            statusTimer.stop();
    }

    function selectCategory(id) {
        if (win.category !== id) {
            win.category = id;
            win.resetSelection();
        }
        searchField.forceActiveFocus();
    }

    function cycleCategory(delta) {
        var chips = win.categoryChips;
        if (chips.length === 0)
            return;
        var cur = 0;
        for (var i = 0; i < chips.length; ++i) {
            if (chips[i].id === win.category) {
                cur = i;
                break;
            }
        }
        var next = (cur + delta + chips.length) % chips.length;
        if (win.category !== chips[next].id) {
            win.category = chips[next].id;
            win.resetSelection();
        }
        searchField.forceActiveFocus();
    }

    function toggle(owner) {
        if (win.open) {
            win.close();
            return;
        }
        win.open = true;
    }

    function close(instant) {
        if (!win.open)
            return;
        if (instant === true) {
            win.closeInstant = true;
            win.open = false;
            win.closeInstant = false;
        } else {
            win.open = false;
        }
    }

    function handleKey(event) {
        var key = event.key;
        var mods = event.modifiers || 0;

        if (key === Qt.Key_Escape) {
            win.close();
            return true;
        }
        if (key === Qt.Key_Return || key === Qt.Key_Enter) {
            win.launchCurrent();
            return true;
        }
        var ctrl = (mods & Qt.ControlModifier) !== 0;
        if (ctrl && key === Qt.Key_J) {
            win.moveSelection(1);
            return true;
        }
        if (ctrl && key === Qt.Key_K) {
            win.moveSelection(-1);
            return true;
        }
        if (key === Qt.Key_PageUp) {
            win.moveSelection(-8);
            return true;
        }
        if (key === Qt.Key_PageDown) {
            win.moveSelection(8);
            return true;
        }
        if (key === Qt.Key_Home) {
            win.selectEdge(false);
            return true;
        }
        if (key === Qt.Key_End) {
            win.selectEdge(true);
            return true;
        }
        if (key === Qt.Key_Tab || key === Qt.Key_Backtab) {
            var backward = key === Qt.Key_Backtab || (mods & Qt.ShiftModifier) !== 0;
            win.cycleCategory(backward ? -1 : 1);
            return true;
        }
        return false;
    }

    onOpenChanged: {
        if (win.open) {
            win.statusMessage = "";
            win.query = "";
            win.category = "all";
            if (searchField.text.length > 0)
                searchField.text = "";
            win.selectedRow = -1;
            win.resetSelection();
            focusTimer.restart();
        } else {
            focusTimer.stop();
            statusTimer.stop();
            win.statusMessage = "";
        }
    }

    onRowsChanged: {
        if (!win.open)
            return;
        var row = (win.selectedRow >= 0 && win.selectedRow < win.rows.length) ? win.rows[win.selectedRow] : null;
        if (!row || row.kind !== "item")
            win.selectedRow = win.firstSelectable();
        Qt.callLater(win.ensureVisible);
    }

    Timer {
        id: focusTimer
        interval: 40
        repeat: false
        onTriggered: if (win.open && searchField) {
            searchField.forceActiveFocus();
            searchField.cursorPosition = searchField.text.length;
        }
    }

    Timer {
        id: statusTimer
        interval: 2400
        repeat: false
        onTriggered: win.statusMessage = ""
    }

    visible: win.open || win.reveal > Theme.panelRevealCutoff
    color: "transparent"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: win.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "nshell-launcher-panel"

    Behavior on reveal {
        enabled: !win.closeInstant

        NumberAnimation {
            duration: win.open ? Theme.durPanelOpen : Theme.durPanelClose
            easing.type: win.open ? Theme.easePanelOpen : Theme.easePanelClose
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: if (win.open)
            win.close()
    }

    Rectangle {
        id: card

        width: Math.min(700, Math.max(320, win.width - 64))
        height: Math.min(win.cardMaxHeight, Math.max(win.cardMinHeight, content.implicitHeight + 28))
        anchors.centerIn: parent
        radius: Theme.radius
        color: Theme.panelBg
        border.width: 1
        border.color: Qt.alpha(Theme.accent, 0.28)
        clip: true

        opacity: win.reveal
        scale: Theme.panelScaleFrom + (1 - Theme.panelScaleFrom) * win.reveal
        transformOrigin: Item.Center
        transform: Translate {
            y: Theme.panelSlide * (1 - win.reveal)
        }

        Behavior on height {
            enabled: win.open && win.reveal >= 0.999
            NumberAnimation {
                duration: Theme.anim
                easing.type: Theme.easeOut
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: if (win.open)
                searchField.forceActiveFocus()
        }

        ColumnLayout {
            id: content
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 14
            spacing: 10
            height: implicitHeight

            // ── Search field ───────────────────────────────────────
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 46
                radius: 11
                color: Theme.fieldBg
                border.width: 1
                border.color: (searchField.activeFocus || win.query.length > 0) ? Qt.alpha(Theme.accent, 0.55) : Qt.alpha(Theme.accent, 0.18)

                Behavior on border.color {
                    ColorAnimation {
                        duration: Theme.durHover
                    }
                }

                IconText {
                    id: searchIcon
                    anchors.left: parent.left
                    anchors.leftMargin: 13
                    text: "search"
                    font.pixelSize: 18
                    fill: 0
                    color: searchField.activeFocus ? Theme.accent : Theme.subtextSoft

                    Behavior on color {
                        ColorAnimation {
                            duration: Theme.durHover
                        }
                    }
                }

                Text {
                    anchors.left: searchField.left
                    anchors.right: searchField.right
                    anchors.verticalCenter: searchField.verticalCenter
                    visible: searchField.text.length === 0
                    text: "Search applications…"
                    color: Qt.alpha(Theme.subtext, 0.65)
                    font.family: Theme.mono
                    font.pixelSize: 15
                    elide: Text.ElideRight
                    renderType: Text.NativeRendering
                }

                TextInput {
                    id: searchField
                    anchors.left: searchIcon.right
                    anchors.leftMargin: 10
                    anchors.right: clearButton.left
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    height: parent.height
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.textSoft
                    selectionColor: Theme.accent
                    selectedTextColor: Theme.bg
                    font.family: Theme.mono
                    font.pixelSize: 15
                    clip: true
                    selectByMouse: true
                    activeFocusOnTab: false

                    onTextChanged: {
                        if (win.query !== searchField.text) {
                            win.query = searchField.text;
                            win.resetSelection();
                        }
                    }

                    Keys.onPressed: function (event) {
                        if (win.handleKey(event))
                            event.accepted = true;
                    }
                }

                Item {
                    id: clearButton
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    width: 26
                    height: 26
                    visible: searchField.text.length > 0

                    IconText {
                        anchors.centerIn: parent
                        text: "close"
                        font.pixelSize: 14
                        fill: 0
                        color: clearMouse.containsMouse ? Theme.urgent : Theme.subtextSoft

                        Behavior on color {
                            ColorAnimation {
                                duration: Theme.durHover
                            }
                        }
                    }

                    MouseArea {
                        id: clearMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            searchField.text = "";
                            win.query = "";
                            win.resetSelection();
                            searchField.forceActiveFocus();
                        }
                    }
                }
            }

            // ── Category chips ─────────────────────────────────────
            Flickable {
                id: chipFlick
                Layout.fillWidth: true
                Layout.preferredHeight: 28
                contentWidth: chipRow.implicitWidth
                contentHeight: height
                interactive: contentWidth > width
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.HorizontalFlick
                clip: true

                Row {
                    id: chipRow
                    height: parent.height
                    spacing: 4

                    Repeater {
                        model: win.categoryChips

                        Rectangle {
                            id: chip
                            required property var modelData
                            readonly property bool active: win.category === chip.modelData.id

                            height: chipRow.height
                            width: chipLabel.implicitWidth + 22
                            radius: height / 2
                            color: chip.active ? Qt.alpha(Theme.accent, 0.16) : (chipMouse.containsMouse ? Theme.controlBgHover : Theme.controlBg)
                            border.width: 1
                            border.color: chip.active ? Qt.alpha(Theme.accent, 0.5) : Qt.alpha(Theme.accent, 0.14)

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

                            Text {
                                id: chipLabel
                                anchors.centerIn: parent
                                text: chip.modelData.label
                                color: chip.active ? Theme.accent : Theme.subtextSoft
                                font.family: Theme.mono
                                font.pixelSize: 11
                                font.bold: chip.active
                                font.letterSpacing: 0.5
                                renderType: Text.NativeRendering

                                Behavior on color {
                                    ColorAnimation {
                                        duration: Theme.durHover
                                    }
                                }
                            }

                            MouseArea {
                                id: chipMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.selectCategory(chip.modelData.id)
                            }
                        }
                    }
                }
            }

            // ── Result list ────────────────────────────────────────
            Item {
                id: listWrap
                Layout.fillWidth: true
                Layout.preferredHeight: win.listHeight

                ListView {
                    id: resultList
                    anchors.fill: parent
                    anchors.rightMargin: 5
                    model: win.rows
                    spacing: 1
                    clip: true
                    interactive: true
                    boundsBehavior: Flickable.StopAtBounds
                    focus: false

                    delegate: Item {
                        id: row
                        required property var modelData
                        required property int index

                        readonly property bool isHeader: modelData && modelData.kind === "header"
                        readonly property bool isHint: modelData && modelData.kind === "hint"
                        readonly property bool isItem: modelData && modelData.kind === "item"
                        readonly property bool selected: isItem && win.selectedRow === row.index

                        width: resultList.width
                        height: isHeader ? 28 : (isHint ? 74 : 50)

                        // Header row
                        Item {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            height: 24
                            visible: row.isHeader

                            Text {
                                id: headerText
                                anchors.left: parent.left
                                anchors.leftMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                text: row.modelData.title || ""
                                color: Theme.subtextSoft
                                font.family: Theme.mono
                                font.pixelSize: 10
                                font.bold: true
                                font.letterSpacing: 1
                                renderType: Text.NativeRendering
                            }

                            Text {
                                anchors.left: headerText.right
                                anchors.leftMargin: 7
                                anchors.verticalCenter: parent.verticalCenter
                                visible: row.modelData.count !== undefined
                                text: String(row.modelData.count || "")
                                color: Qt.alpha(Theme.subtext, 0.6)
                                font.family: Theme.mono
                                font.pixelSize: 9
                                renderType: Text.NativeRendering
                            }

                            Rectangle {
                                anchors.left: parent.left
                                anchors.leftMargin: 8
                                anchors.right: parent.right
                                anchors.rightMargin: 8
                                anchors.bottom: parent.bottom
                                height: 1
                                color: Qt.alpha(Theme.accent, 0.12)
                            }
                        }

                        // Hint / empty / loading row
                        Item {
                            anchors.fill: parent
                            visible: row.isHint

                            Column {
                                anchors.centerIn: parent
                                width: parent.width - 48
                                spacing: 6

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: row.modelData.glyph || "search_off"
                                    font.family: Theme.material
                                    font.pixelSize: 24
                                    color: Qt.alpha(Theme.subtext, 0.65)
                                    renderType: Text.QtRendering
                                    font.variableAxes: ({
                                            "FILL": 0
                                        })
                                }

                                Text {
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    text: row.modelData.title || ""
                                    color: Theme.textSoft
                                    font.family: Theme.mono
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                    wrapMode: Text.WordWrap
                                    renderType: Text.NativeRendering
                                }

                                Text {
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    text: row.modelData.subtitle || ""
                                    color: Theme.subtextSoft
                                    font.family: Theme.mono
                                    font.pixelSize: 10
                                    wrapMode: Text.WordWrap
                                    renderType: Text.NativeRendering
                                }
                            }
                        }

                        // Selected / hovered background
                        Rectangle {
                            id: rowBackground
                            visible: row.isItem
                            anchors.fill: parent
                            anchors.leftMargin: 4
                            anchors.rightMargin: 4
                            radius: 8
                            color: row.selected ? Qt.alpha(Theme.accent, 0.14) : (rowMouse.containsMouse ? Theme.controlBgHover : "transparent")
                            border.width: 1
                            border.color: row.selected ? Qt.alpha(Theme.accent, 0.38) : "transparent"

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
                        }

                        Rectangle {
                            visible: row.isItem
                            width: 2
                            height: 18
                            anchors.left: parent.left
                            anchors.leftMargin: 4
                            anchors.verticalCenter: parent.verticalCenter
                            radius: 1
                            color: Theme.accent
                            opacity: row.selected ? 1 : 0

                            Behavior on opacity {
                                NumberAnimation {
                                    duration: Theme.durHover
                                }
                            }
                        }

                        // App icon tile
                        Rectangle {
                            id: iconTile
                            visible: row.isItem
                            width: 32
                            height: 32
                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            radius: 9
                            color: row.selected ? Qt.alpha(Theme.accent, 0.16) : Qt.alpha(Theme.accent, 0.08)
                            border.width: 1
                            border.color: Qt.alpha(Theme.accent, row.selected ? 0.45 : 0.14)
                            scale: row.selected ? 1.04 : 1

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
                            Behavior on scale {
                                NumberAnimation {
                                    duration: Theme.durHover
                                    easing.type: Theme.easeOut
                                }
                            }

                            IconImage {
                                anchors.centerIn: parent
                                implicitSize: 22
                                asynchronous: true
                                source: String(row.modelData.iconSource || "")
                                visible: source !== ""
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: String(row.modelData.iconSource || "") === ""
                                text: "apps"
                                font.family: Theme.material
                                font.pixelSize: 16
                                color: row.selected ? Theme.accent : Theme.subtextSoft
                                renderType: Text.QtRendering
                            }
                        }

                        // Optional terminal badge
                        Item {
                            id: meta
                            visible: row.isItem && row.modelData.runInTerminal === true
                            anchors.right: parent.right
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            width: visible ? terminalBadge.implicitWidth + 12 : 0
                            height: 18

                            Rectangle {
                                id: terminalBadge
                                anchors.centerIn: parent
                                implicitWidth: terminalLabel.implicitWidth + 12
                                implicitHeight: 18
                                width: implicitWidth
                                height: implicitHeight
                                radius: 9
                                color: Qt.alpha(Theme.accent, 0.12)
                                border.width: 1
                                border.color: Qt.alpha(Theme.accent, 0.22)

                                Text {
                                    id: terminalLabel
                                    anchors.centerIn: parent
                                    text: "TERMINAL"
                                    color: Theme.accent
                                    font.family: Theme.mono
                                    font.pixelSize: 9
                                    font.bold: true
                                    font.letterSpacing: 0.6
                                    renderType: Text.NativeRendering
                                }
                            }
                        }

                        Column {
                            visible: row.isItem
                            anchors.left: iconTile.right
                            anchors.leftMargin: 10
                            anchors.right: meta.left
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1

                            Text {
                                width: parent.width
                                text: row.modelData.title || ""
                                color: row.selected ? Theme.accent : Theme.textSoft
                                font.family: Theme.mono
                                font.pixelSize: 12
                                font.weight: row.selected ? Font.Medium : Font.Normal
                                elide: Text.ElideRight
                                renderType: Text.NativeRendering

                                Behavior on color {
                                    ColorAnimation {
                                        duration: Theme.durHover
                                    }
                                }
                            }

                            Text {
                                width: parent.width
                                text: row.modelData.subtitle || ""
                                visible: text.length > 0
                                color: Qt.alpha(Theme.subtext, 0.85)
                                font.family: Theme.mono
                                font.pixelSize: 10
                                elide: Text.ElideRight
                                renderType: Text.NativeRendering
                            }
                        }

                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: row.isItem
                            cursorShape: row.isItem ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onEntered: {
                                if (row.isItem)
                                    win.selectedRow = row.index;
                            }
                            onClicked: {
                                if (row.isItem) {
                                    win.selectedRow = row.index;
                                    win.activateIndex(row.index);
                                }
                            }
                        }
                    }
                }

                // Thin scroll indicator when the list overflows
                Rectangle {
                    visible: resultList.contentHeight > resultList.height + 1
                    width: 3
                    radius: 1.5
                    color: Qt.alpha(Theme.accent, 0.45)
                    height: Math.max(24, resultList.height * resultList.height / Math.max(1, resultList.contentHeight))
                    x: listWrap.width - 5
                    y: (resultList.height - height) * Math.max(0, Math.min(1, resultList.contentY / Math.max(1, resultList.contentHeight - resultList.height)))
                }
            }

            // ── Footer ─────────────────────────────────────────────
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 20

                // Rectangle {
                //     anchors.top: parent.top
                //     anchors.left: parent.left
                //     anchors.right: parent.right
                //     height: 1
                //     color: Qt.alpha(Theme.accent, 0.16)
                // }

                RowLayout {
                    anchors.fill: parent
                    anchors.topMargin: 4
                    anchors.leftMargin: 2
                    anchors.rightMargin: 2
                    spacing: 10

                    Text {
                        Layout.fillWidth: true
                        text: win.statusMessage.length > 0 ? win.statusMessage : win.footerHint
                        color: win.statusMessage.length > 0 ? Theme.urgent : Qt.alpha(Theme.subtext, 0.55)
                        font.family: Theme.mono
                        font.pixelSize: 9
                        elide: Text.ElideRight
                        renderType: Text.NativeRendering

                        Behavior on color {
                            ColorAnimation {
                                duration: Theme.durHover
                            }
                        }
                    }

                    Text {
                        text: win.categoryLabel(win.category) + " · " + win.resultCount
                        color: Qt.alpha(Theme.subtext, 0.55)
                        font.family: Theme.mono
                        font.pixelSize: 9
                        font.bold: true
                        font.letterSpacing: 0.6
                        renderType: Text.NativeRendering
                    }
                }
            }
        }
    }
}
