import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.services
import qs.components
import qs.theme

PanelWindow {
    id: win

    property var barWindow: null
    property bool open: false
    property bool centered: false
    property bool navigationMode: false
    property string query: ""
    property string category: "all"

    readonly property real barOffsetX: win.barWindow ? (win.width - win.barWindow.width) / 2 : 0
    readonly property real barOffsetY: win.barWindow ? win.barWindow.margins.top : 12
    readonly property real barBottom: win.barOffsetY + (win.barWindow ? win.barWindow.height : 36)
    readonly property int panelWidth: Math.min(680, Math.max(320, win.width - 24))
    readonly property int columns: win.panelWidth >= 620 ? 4 : (win.panelWidth >= 460 ? 3 : 2)
    readonly property int cellHeight: 88
    readonly property int maxGridHeight: Math.max(176, Math.min(440, win.height - (win.centered ? 48 : win.barBottom) - 260))

    readonly property var results: {
        var q = win.query;
        var cat = win.category;
        var rev = Launcher.rev;
        return Launcher.filtered(q, cat);
    }
    readonly property int resultCount: win.results.length
    readonly property int rowCount: win.resultCount > 0 ? Math.ceil(win.resultCount / win.columns) : 1
    readonly property real gridHeight: Math.min(win.maxGridHeight, Math.max(win.cellHeight, win.rowCount * win.cellHeight))

    readonly property var categoryChips: {
        var rev = Launcher.rev;
        var counts = Launcher.groupCounts;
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

    property real reveal: win.open ? 1 : 0

    function resetSelection() {
        launcherGrid.currentIndex = win.results.length > 0 ? 0 : -1;
        if (win.results.length > 0)
            launcherGrid.positionViewAtBeginning();
    }

    function toggle(owner) {
        if (win.open) {
            win.close();
            return;
        }
        win.open = true;
    }

    function close() {
        if (win.open)
            win.open = false;
    }

    function enterInsertMode(clear) {
        win.navigationMode = false;
        searchInput.forceActiveFocus();
        if (clear === true) {
            searchInput.text = "";
            win.query = "";
            win.resetSelection();
        }
    }

    function enterNavigationMode() {
        if (!win.open)
            return;
        win.navigationMode = true;
        card.forceActiveFocus();
    }

    function clearQuery() {
        if (searchInput.text.length > 0)
            searchInput.text = "";
        win.query = "";
        win.resetSelection();
    }

    function handleEscape() {
        win.close();
    }

    function selectCategory(id) {
        if (win.category !== id) {
            win.category = id;
            win.resetSelection();
        }
        win.enterInsertMode();
    }

    function cycleCategory(delta) {
        var chips = win.categoryChips;
        if (chips.length === 0)
            return;
        var cur = 0;
        for (var i = 0; i < chips.length; i++) {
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
        win.navigationMode = true;
        card.forceActiveFocus();
    }

    function moveSelection(dx, dy) {
        var n = win.results.length;
        if (n === 0)
            return;

        var cols = win.columns;
        var cur = launcherGrid.currentIndex;
        if (cur < 0 || cur >= n)
            cur = 0;

        var row = Math.floor(cur / cols);
        var col = cur % cols;
        var rows = Math.ceil(n / cols);

        if (dx !== 0) {
            col = (col + dx + cols) % cols;
            var nextCol = row * cols + col;
            if (nextCol >= n)
                nextCol = n - 1;
            cur = nextCol;
        } else if (dy !== 0) {
            row = (row + dy + rows) % rows;
            var nextRow = row * cols + col;
            if (nextRow >= n)
                nextRow = Math.min(n - 1, row * cols + cols - 1);
            cur = nextRow;
        }

        launcherGrid.currentIndex = cur;
        launcherGrid.positionViewAtIndex(cur, GridView.Contain);
    }

    function launchCurrent() {
        var n = win.results.length;
        if (n === 0)
            return;
        var idx = launcherGrid.currentIndex;
        if (idx < 0 || idx >= n)
            idx = 0;
        win.launchApp(win.results[idx]);
    }

    function launchApp(app) {
        if (!app)
            return;
        Launcher.launch(app);
        win.close();
    }

    function handleKey(event) {
        var key = event.key;
        var mods = event.modifiers;
        var shift = (mods & Qt.ShiftModifier) !== 0;

        if (key === Qt.Key_Escape) {
            if (searchInput.activeFocus)
                win.enterNavigationMode();
            else
                win.close();
            return true;
        }

        if (key === Qt.Key_Tab || key === Qt.Key_Backtab) {
            win.cycleCategory((key === Qt.Key_Backtab || shift) ? -1 : 1);
            return true;
        }

        if (key === Qt.Key_Return || key === Qt.Key_Enter) {
            win.launchCurrent();
            return true;
        }

        if (win.navigationMode) {
            var blocked = mods & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier);
            if (!blocked) {
                if (key === Qt.Key_H || key === Qt.Key_Left) {
                    win.moveSelection(-1, 0);
                    return true;
                }
                if (key === Qt.Key_J || key === Qt.Key_Down) {
                    win.moveSelection(0, 1);
                    return true;
                }
                if (key === Qt.Key_K || key === Qt.Key_Up) {
                    win.moveSelection(0, -1);
                    return true;
                }
                if (key === Qt.Key_L || key === Qt.Key_Right) {
                    win.moveSelection(1, 0);
                    return true;
                }
                if (key === Qt.Key_I) {
                    win.enterInsertMode(false);
                    return true;
                }
                if (key === Qt.Key_Slash) {
                    win.enterInsertMode(true);
                    return true;
                }
            }
        }
        return false;
    }

    onOpenChanged: {
        if (win.open) {
            win.query = "";
            win.category = "all";
            win.navigationMode = false;
            searchInput.text = "";
            launcherGrid.currentIndex = win.results.length > 0 ? 0 : -1;
            focusTimer.restart();
        } else {
            win.query = "";
            win.category = "all";
            win.navigationMode = false;
            if (searchInput.text.length > 0)
                searchInput.text = "";
            focusTimer.stop();
        }
    }

    Timer {
        id: focusTimer
        interval: 40
        repeat: false
        onTriggered: if (win.open) {
            win.navigationMode = false;
            searchInput.forceActiveFocus();
        }
    }

    visible: win.open || win.reveal > 0.001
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
        NumberAnimation {
            duration: win.open ? Theme.durPanelOpen : Theme.durPanelClose
            easing.type: Theme.easeOut
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: win.close()
    }

    Rectangle {
        id: card

        width: win.panelWidth
        height: win.centered ? Math.min(win.height - 48, col.implicitHeight + 28) : Math.min(win.height - win.barBottom - 24, col.implicitHeight + 28)
        radius: 10

        Behavior on width {
            NumberAnimation {
                duration: Theme.anim
                easing.type: Theme.easeOut
            }
        }

        Behavior on height {
            NumberAnimation {
                duration: Theme.anim
                easing.type: Theme.easeOut
            }
        }
        color: Qt.alpha(Theme.bg, .5)
        border.width: 1
        border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)
        opacity: win.reveal
        scale: 0.985 + 0.015 * win.reveal
        transformOrigin: win.centered ? Item.Center : Item.Top
        focus: win.open
        clip: true

        x: win.centered ? Math.round((win.width - width) / 2) : Math.round(Math.max(6, Math.min(win.width - width - 6, (win.width - width) / 2)))
        y: win.centered ? Math.round((win.height - height) / 2) + 4 * (1 - win.reveal) : win.barBottom + 8 + 4 * (1 - win.reveal)

        Keys.onPressed: function (event) {
            if (win.handleKey(event))
                event.accepted = true;
        }

        MouseArea {
            anchors.fill: parent
            onClicked: if (win.open)
                win.enterInsertMode()
        }

        Column {
            id: col
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 14
            spacing: 10

            // ── header ──────────────────────────────────────────────
            Item {
                width: parent.width
                height: 26

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Item {
                        width: 18
                        height: 18

                        Shape {
                            anchors.fill: parent
                            preferredRendererType: Shape.CurveRenderer
                            fillMode: Shape.PreserveAspectFit

                            ShapePath {
                                fillColor: Theme.accent
                                strokeColor: "transparent"
                                PathSvg {
                                    path: "M320.7 56.2C296.6 115.2 282.1 153.9 255.3 211.2C271.7 228.6 291.9 248.8 324.7 271.7C289.5 257.2 265.5 242.8 247.5 227.7C213.2 299.3 159.4 401.2 50.3 597.1C136 547.6 202.5 517.1 264.4 505.5C261.7 494.1 260.3 481.7 260.4 468.8L260.5 466.1C261.9 411.2 290.4 368.9 324.3 371.7C358.2 374.5 384.5 421.5 383.1 476.4C382.8 486.7 381.7 496.6 379.7 505.8C440.9 517.8 506.7 548.2 591.3 597C574.6 566.3 559.7 538.7 545.5 512.3C523.1 494.9 499.8 472.4 452.2 447.9C484.9 456.4 508.5 466.2 526.7 477.2C382.2 208.1 370.5 172.4 320.9 56.1z"
                                }
                            }
                        }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "LAUNCHER"
                        color: Theme.text
                        font.family: Theme.mono
                        font.pixelSize: 14
                        font.letterSpacing: 2
                        font.weight: Font.Medium
                        renderType: Text.NativeRendering
                    }
                }

                Item {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 22
                    height: 22

                    IconText {
                        anchors.centerIn: parent
                        text: "close"
                        font.pixelSize: 14
                        color: closeArea.containsMouse ? Theme.urgent : Theme.subtext

                        Behavior on color {
                            ColorAnimation {
                                duration: Theme.durHover
                            }
                        }
                    }

                    MouseArea {
                        id: closeArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.close()
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
            }

            // ── search ──────────────────────────────────────────────
            Rectangle {
                width: parent.width
                height: 40
                radius: 8
                color: Qt.alpha(Theme.surface, .5)
                border.width: 1
                border.color: searchInput.activeFocus ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.55) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22)

                Behavior on border.color {
                    ColorAnimation {
                        duration: Theme.durHover
                    }
                }

                IconText {
                    id: searchIcon
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    text: "search"
                    font.pixelSize: 18
                    color: searchInput.activeFocus ? Theme.accent : Theme.subtext
                }

                Text {
                    anchors.left: searchInput.left
                    anchors.right: searchInput.right
                    anchors.verticalCenter: searchInput.verticalCenter
                    visible: searchInput.text.length === 0
                    text: "Search applications…"
                    color: Qt.rgba(Theme.subtext.r, Theme.subtext.g, Theme.subtext.b, 0.65)
                    font.family: Theme.mono
                    font.pixelSize: 14
                    elide: Text.ElideRight
                    renderType: Text.NativeRendering
                }

                TextInput {
                    id: searchInput
                    anchors.left: searchIcon.right
                    anchors.leftMargin: 9
                    anchors.right: clearButton.left
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    height: 24
                    color: Theme.text
                    selectionColor: Theme.accent
                    selectedTextColor: Theme.bg
                    font.family: Theme.mono
                    font.pixelSize: 14
                    renderType: Text.NativeRendering
                    clip: true
                    selectByMouse: true
                    verticalAlignment: TextInput.AlignVCenter

                    onTextChanged: {
                        if (win.query !== searchInput.text) {
                            win.query = searchInput.text;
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
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    width: 26
                    height: 26
                    visible: searchInput.text.length > 0

                    IconText {
                        anchors.centerIn: parent
                        text: "close"
                        font.pixelSize: 14
                        color: clearMouse.containsMouse ? Theme.urgent : Theme.subtext
                    }

                    MouseArea {
                        id: clearMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            win.clearQuery();
                            win.enterInsertMode();
                        }
                    }
                }
            }

            // ── categories ──────────────────────────────────────────
            Item {
                width: parent.width
                height: 24
                clip: true

                Row {
                    spacing: 6

                    Repeater {
                        model: win.categoryChips

                        delegate: Rectangle {
                            id: chip
                            required property var modelData
                            readonly property bool active: win.category === modelData.id

                            width: chipContent.implicitWidth + 20
                            height: 24
                            radius: 6
                            color: chip.active ? Qt.alpha(Theme.accent, 0.16) : (chipMouse.containsMouse ? Qt.alpha(Theme.surfaceHigh, .5) : Qt.alpha(Theme.surface, .5))
                            border.width: 1
                            border.color: chip.active ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.5) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)

                            Behavior on color {
                                ColorAnimation {
                                    duration: Theme.durHover
                                }
                            }

                            Row {
                                id: chipContent
                                anchors.centerIn: parent
                                spacing: 5

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: chip.modelData.label
                                    color: chip.active ? Theme.accent : Qt.alpha(Theme.subtext, .5)
                                    font.family: Theme.mono
                                    font.pixelSize: 10
                                    font.letterSpacing: 1
                                    renderType: Text.NativeRendering
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: String(chip.modelData.count)
                                    color: chip.active ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.8) : Qt.rgba(Theme.subtext.r, Theme.subtext.g, Theme.subtext.b, 0.6)
                                    font.family: Theme.mono
                                    font.pixelSize: 9
                                    renderType: Text.NativeRendering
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

            // ── results grid ────────────────────────────────────────
            Item {
                width: parent.width
                height: win.gridHeight
                clip: true

                GridView {
                    id: launcherGrid
                    anchors.fill: parent
                    cellWidth: width / win.columns
                    cellHeight: win.cellHeight
                    clip: true
                    interactive: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: win.results
                    currentIndex: win.results.length > 0 ? 0 : -1
                    highlightFollowsCurrentItem: false

                    onCountChanged: {
                        if (win.results.length === 0) {
                            currentIndex = -1;
                        } else if (currentIndex < 0 || currentIndex >= win.results.length) {
                            currentIndex = 0;
                        }
                    }

                    delegate: Item {
                        id: appCell
                        required property var modelData
                        required property int index
                        readonly property bool selected: launcherGrid.currentIndex === appCell.index
                        readonly property bool hovered: appMouse.containsMouse

                        width: launcherGrid.cellWidth
                        height: launcherGrid.cellHeight

                        Rectangle {
                            id: appBg

                            anchors.fill: parent
                            anchors.margins: 4
                            radius: 8
                            color: Qt.alpha(Theme.surface, .5)
                            border.width: 1
                            border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12)

                            // Overlay highlight: hover/selected
                            Rectangle {
                                anchors.fill: parent
                                radius: parent.radius
                                color: Qt.alpha(Theme.accent, 0.14)
                                border.width: 1
                                border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.5)
                                opacity: appCell.selected ? 1 : 0

                                Behavior on opacity {
                                    NumberAnimation {
                                        duration: Theme.durHover
                                        easing.type: Theme.easeOut
                                    }
                                }
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: parent.radius
                                color: Qt.alpha(Theme.surfaceHigh, .4)
                                border.width: 1
                                border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25)
                                opacity: appCell.hovered && !appCell.selected ? 1 : 0

                                Behavior on opacity {
                                    NumberAnimation {
                                        duration: Theme.durHover
                                        easing.type: Theme.easeOut
                                    }
                                }
                            }

                            Row {
                                anchors.left: parent.left
                                anchors.leftMargin: 10
                                anchors.right: parent.right
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 9

                                Rectangle {
                                    width: 38
                                    height: 38
                                    radius: 9
                                    color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.10)
                                    border.width: 1
                                    border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)

                                    IconImage {
                                        anchors.centerIn: parent
                                        implicitSize: 26
                                        asynchronous: true
                                        source: Launcher.iconSource(appCell.modelData)
                                    }
                                }

                                Column {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 38 - 9 - (appCell.modelData.runInTerminal ? 14 : 0)
                                    spacing: 2

                                    Text {
                                        width: parent.width
                                        text: appCell.modelData.name
                                        color: appCell.selected ? Theme.accent : Theme.text
                                        font.family: Theme.mono
                                        font.pixelSize: 12
                                        font.weight: appCell.selected ? Font.Medium : Font.Normal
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
                                        text: Launcher.subtitle(appCell.modelData)
                                        visible: text.length > 0
                                        color: Theme.subtext
                                        font.family: Theme.mono
                                        font.pixelSize: 10
                                        elide: Text.ElideRight
                                        renderType: Text.NativeRendering
                                    }
                                }
                            }

                            IconText {
                                visible: appCell.modelData.runInTerminal === true
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.topMargin: 6
                                anchors.rightMargin: 7
                                text: "terminal"
                                font.pixelSize: 11
                                color: Qt.rgba(Theme.subtext.r, Theme.subtext.g, Theme.subtext.b, 0.7)
                            }

                            MouseArea {
                                id: appMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: launcherGrid.currentIndex = appCell.index
                                onClicked: win.launchApp(appCell.modelData)
                            }
                        }
                    }
                }

                // thin scroll indicator when the grid overflows
                Rectangle {
                    visible: launcherGrid.contentHeight > launcherGrid.height + 1
                    width: 3
                    radius: 1.5
                    color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.45)
                    height: Math.max(24, launcherGrid.height * launcherGrid.height / Math.max(1, launcherGrid.contentHeight))
                    x: parent.width - 5
                    y: (launcherGrid.height - height) * Math.max(0, Math.min(1, launcherGrid.contentY / Math.max(1, launcherGrid.contentHeight - launcherGrid.height)))
                }

                // empty / loading state
                Column {
                    anchors.centerIn: parent
                    visible: win.results.length === 0
                    spacing: 6

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Launcher.ready ? "search_off" : "hourglass_top"
                        color: Qt.rgba(Theme.subtext.r, Theme.subtext.g, Theme.subtext.b, 0.6)
                        font.family: Theme.material
                        font.pixelSize: 28
                        renderType: Text.QtRendering
                        font.variableAxes: ({
                                "FILL": 0
                            })
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Launcher.ready ? "No applications found" : "Loading applications…"
                        color: Theme.subtext
                        font.family: Theme.mono
                        font.pixelSize: 12
                        renderType: Text.NativeRendering
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: Launcher.ready && win.query.length > 0
                        text: "Try a different search or category"
                        color: Qt.rgba(Theme.subtext.r, Theme.subtext.g, Theme.subtext.b, 0.65)
                        font.family: Theme.mono
                        font.pixelSize: 10
                        renderType: Text.NativeRendering
                    }
                }
            }

            // ── footer ──────────────────────────────────────────────
            Item {
                width: parent.width
                height: 22

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 12

                    Repeater {
                        model: [
                            {
                                key: "esc",
                                label: "close"
                            },
                            {
                                key: "tab",
                                label: "category"
                            },
                            {
                                key: "hjkl",
                                label: "move"
                            },
                            {
                                key: "i /",
                                label: "search"
                            },
                            {
                                key: "enter",
                                label: "launch"
                            }
                        ]

                        delegate: Row {
                            required property var modelData
                            spacing: 5

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: keyText.implicitWidth + 10
                                height: 18
                                radius: 4
                                color: Theme.surface
                                border.width: 1
                                border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)

                                Text {
                                    id: keyText
                                    anchors.centerIn: parent
                                    text: modelData.key
                                    color: Theme.subtext
                                    font.family: Theme.mono
                                    font.pixelSize: 9
                                    renderType: Text.NativeRendering
                                }
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.label
                                color: Qt.rgba(Theme.subtext.r, Theme.subtext.g, Theme.subtext.b, 0.75)
                                font.family: Theme.mono
                                font.pixelSize: 10
                                renderType: Text.NativeRendering
                            }
                        }
                    }
                }

                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: win.resultCount === Launcher.apps.length ? (Launcher.apps.length + (Launcher.apps.length === 1 ? " app" : " apps")) : (win.resultCount + " of " + Launcher.apps.length + " apps")
                    color: Qt.rgba(Theme.subtext.r, Theme.subtext.g, Theme.subtext.b, 0.7)
                    font.family: Theme.mono
                    font.pixelSize: 10
                    renderType: Text.NativeRendering
                }
            }
        }
    }
}
