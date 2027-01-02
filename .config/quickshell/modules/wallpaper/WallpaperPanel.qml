import QtQuick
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
    property string selectedPath: ""
    property int selectedSourceIndex: 0
    property var sourceChoiceByPath: ({})
    property string selectedScheme: "scheme-tonal-spot"
    property bool schemeMenuOpen: false
    property bool sortMenuOpen: false
    property bool pendingG: false
    property string focusSection: "library"
    property int currentButton: 0
    property int schemeFocusIndex: 0
    property int sortFocusIndex: 0

    // Visual top-to-bottom order in the panel.
    readonly property var sectionOrder: ["current", "source", "scheme", "library"]

    readonly property var schemeChoices: [
        {
            value: "scheme-tonal-spot",
            label: "Tonal spot"
        },
        {
            value: "scheme-vibrant",
            label: "Vibrant"
        },
        {
            value: "scheme-content",
            label: "Content"
        },
        {
            value: "scheme-expressive",
            label: "Expressive"
        },
        {
            value: "scheme-fidelity",
            label: "Fidelity"
        },
        {
            value: "scheme-fruit-salad",
            label: "Fruit salad"
        },
        {
            value: "scheme-monochrome",
            label: "Monochrome"
        },
        {
            value: "scheme-neutral",
            label: "Neutral"
        },
        {
            value: "scheme-rainbow",
            label: "Rainbow"
        },
        {
            value: "scheme-smart",
            label: "Smart"
        }
    ]

    readonly property real barOffsetX: win.barWindow ? (win.width - win.barWindow.width) / 2 : 0
    readonly property real barOffsetY: win.barWindow ? win.barWindow.margins.top : 12
    readonly property real barBottom: win.barOffsetY + (win.barWindow ? win.barWindow.height : 36)
    readonly property int panelWidth: Math.min(860, Math.max(320, win.width - 24))
    readonly property int columns: win.panelWidth >= 760 ? 4 : (win.panelWidth >= 560 ? 3 : 2)
    readonly property int cellHeight: 126
    readonly property int scrollGutter: 5
    readonly property int scrollInset: 12
    readonly property int maxGridHeight: Math.max(126, Math.min(378, win.height - (win.centered ? 48 : win.barBottom) - 488))

    readonly property var results: {
        var q = win.query;
        var rev = Wallpaper.rev;
        var sort = Wallpaper.sortMode;
        return Wallpaper.filtered(q);
    }
    readonly property int resultCount: win.results.length
    readonly property int rowCount: win.resultCount > 0 ? Math.ceil(win.resultCount / win.columns) : 1
    readonly property real gridHeight: Math.min(win.maxGridHeight, Math.max(win.cellHeight, win.rowCount * win.cellHeight))

    readonly property var selectedItem: {
        var rev = Wallpaper.rev;
        var path = win.selectedPath;
        for (var i = 0; i < Wallpaper.wallpapers.length; i++) {
            if (Wallpaper.wallpapers[i].path === path)
                return Wallpaper.wallpapers[i];
        }
        return null;
    }
    readonly property string selectedName: win.selectedItem ? win.selectedItem.name : (win.selectedPath.length > 0 ? Wallpaper.baseName(win.selectedPath) : "No wallpaper selected")
    readonly property string selectedMeta: win.selectedItem ? (win.selectedItem.folder + " · " + win.selectedItem.ext + " · " + win.selectedItem.sizeLabel) : "Choose an image from the library"
    readonly property bool selectedApplying: Wallpaper.applying && Wallpaper.applyingPath === win.selectedPath
    readonly property var selectedSourceColors: {
        var rev = Wallpaper.sourceColorsRev;
        var path = win.selectedPath;
        if (path.length > 0 && Wallpaper.sourceColorsPath === path)
            return Wallpaper.sourceColors;
        return Wallpaper.cachedSourceColors(path);
    }
    readonly property bool sourceLoading: Wallpaper.sourceColorsLoading && Wallpaper.sourceColorsPath === win.selectedPath
    readonly property string selectedSourceHex: (win.selectedSourceIndex >= 0 && win.selectedSourceIndex < win.selectedSourceColors.length) ? win.selectedSourceColors[win.selectedSourceIndex] : ""
    readonly property string statusLine: {
        if (Wallpaper.error !== "")
            return Wallpaper.error;
        if (Wallpaper.applying) {
            if (Wallpaper.applyingPath === win.selectedPath) {
                var idx = Wallpaper.applyingSourceIndex;
                if (idx >= 0 && idx < win.selectedSourceColors.length)
                    return "matugen source " + win.selectedSourceColors[idx] + " · awww random transition…";
                return "Running matugen + awww random transition…";
            }
            return "Applying " + Wallpaper.baseName(Wallpaper.applyingPath) + "…";
        }
        if (Wallpaper.scanning && !Wallpaper.ready)
            return "Scanning wallpaper library…";
        if (win.sourceLoading)
            return "Reading source colors from matugen…";
        if (win.selectedPath.length > 0 && win.selectedSourceColors.length === 0)
            return "No source colors found — apply uses saturation";
        return "Pick a source color to apply, or press Enter";
    }
    readonly property var paletteSwatches: [
        {
            color: Theme.accent,
            label: "primary"
        },
        {
            color: Theme.secondary,
            label: "secondary"
        },
        {
            color: Theme.tertiary,
            label: "tertiary"
        },
        {
            color: Theme.surfaceHigh,
            label: "surface high"
        },
        {
            color: Theme.surface,
            label: "surface"
        },
        {
            color: Theme.bg,
            label: "background"
        }
    ]

    property real reveal: 0

    property bool closeInstant: false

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

    function enterInsertMode(clear) {
        win.navigationMode = false;
        win.schemeMenuOpen = false;
        win.sortMenuOpen = false;
        win.pendingG = false;
        ggTimer.stop();
        searchInput.forceActiveFocus();
        if (clear === true) {
            searchInput.text = "";
            win.query = "";
        }
    }

    function enterNavigationMode() {
        if (!win.open)
            return;
        win.navigationMode = true;
        win.focusSection = "library";
        win.schemeMenuOpen = false;
        win.sortMenuOpen = false;
        card.forceActiveFocus();
    }

    function clearQuery() {
        if (searchInput.text.length > 0)
            searchInput.text = "";
        win.query = "";
        win.enterInsertMode();
    }

    function handleEscape() {
        if (win.sortMenuOpen) {
            win.sortMenuOpen = false;
            return;
        }
        if (win.schemeMenuOpen) {
            win.schemeMenuOpen = false;
            return;
        }
        win.close();
    }

    function schemeIndex(value) {
        for (var i = 0; i < win.schemeChoices.length; i++) {
            if (win.schemeChoices[i].value === value)
                return i;
        }
        return 0;
    }

    function sortIndex(value) {
        for (var i = 0; i < Wallpaper.sortChoices.length; i++) {
            if (Wallpaper.sortChoices[i].value === value)
                return i;
        }
        return 0;
    }

    function openSortMenu() {
        win.navigationMode = true;
        win.focusSection = "library";
        win.schemeMenuOpen = false;
        win.sortMenuOpen = true;
        win.sortFocusIndex = win.sortIndex(Wallpaper.sortMode);
        card.forceActiveFocus();
    }

    function toggleSortMenu() {
        if (win.sortMenuOpen) {
            win.sortMenuOpen = false;
            return;
        }
        win.schemeMenuOpen = false;
        win.sortMenuOpen = true;
        win.sortFocusIndex = win.sortIndex(Wallpaper.sortMode);
        card.forceActiveFocus();
    }

    function moveSortFocus(delta) {
        var n = Wallpaper.sortChoices.length;
        if (n === 0)
            return;
        var cur = win.sortFocusIndex;
        if (cur < 0 || cur >= n)
            cur = 0;
        win.sortFocusIndex = (cur + delta + n) % n;
    }

    function chooseSort(value, keepFocus) {
        if (!Wallpaper.isSortMode(value))
            return;
        Wallpaper.setSortMode(value);
        win.sortMenuOpen = false;
        win.focusSection = "library";
        if (keepFocus === true) {
            win.navigationMode = true;
            card.forceActiveFocus();
        } else {
            win.enterInsertMode();
        }
    }

    function cycleSection(delta) {
        if (!win.navigationMode) {
            win.navigationMode = true;
            // First Tab leaves the search input for the wallpaper grid.
            // Shift+Tab enters the section just before it in the cycle.
            win.focusSection = delta > 0 ? "library" : "scheme";
        } else {
            var cur = win.sectionOrder.indexOf(win.focusSection);
            if (cur < 0)
                cur = 0;
            var next = (cur + delta + win.sectionOrder.length) % win.sectionOrder.length;
            win.focusSection = win.sectionOrder[next];
        }
        win.schemeMenuOpen = false;
        win.sortMenuOpen = false;
        if (win.focusSection === "scheme")
            win.schemeFocusIndex = win.schemeIndex(win.selectedScheme);
        card.forceActiveFocus();
    }

    function jumpToSection(section) {
        if (!win.open)
            return;
        win.navigationMode = true;
        win.focusSection = section;
        win.schemeMenuOpen = false;
        win.sortMenuOpen = false;
        if (section === "scheme")
            win.schemeFocusIndex = win.schemeIndex(win.selectedScheme);
        card.forceActiveFocus();
    }

    function moveSourceColor(delta) {
        var n = win.selectedSourceColors.length;
        if (n === 0)
            return;
        var cur = win.selectedSourceIndex;
        if (cur < 0 || cur >= n)
            cur = 0;
        win.selectedSourceIndex = (cur + delta + n) % n;
    }

    function moveCurrentButton(delta) {
        win.currentButton = (win.currentButton + delta + 2) % 2;
    }

    function moveSchemeFocus(dx, dy) {
        var n = win.schemeChoices.length;
        if (n === 0)
            return;
        var cols = 2;
        var rows = Math.ceil(n / cols);
        var cur = win.schemeFocusIndex;
        if (cur < 0 || cur >= n)
            cur = 0;
        var row = Math.floor(cur / cols);
        var col = cur % cols;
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
                nextRow = n - 1;
            cur = nextRow;
        }
        win.schemeFocusIndex = cur;
    }

    function ensureSelection() {
        var list = win.results;
        if (list.length === 0) {
            wallGrid.currentIndex = -1;
            return;
        }

        var idx = -1;
        if (win.selectedPath.length > 0) {
            for (var i = 0; i < list.length; i++) {
                if (list[i].path === win.selectedPath) {
                    idx = i;
                    break;
                }
            }
        }
        if (idx < 0 && Wallpaper.currentPath.length > 0) {
            for (var j = 0; j < list.length; j++) {
                if (list[j].path === Wallpaper.currentPath) {
                    idx = j;
                    break;
                }
            }
        }
        if (idx < 0)
            idx = 0;

        wallGrid.currentIndex = idx;
        win.selectedPath = list[idx].path;
        wallGrid.positionViewAtIndex(idx, GridView.Contain);
    }

    function selectEdge(last) {
        var n = win.results.length;
        if (n === 0)
            return;
        var idx = last ? n - 1 : 0;
        win.navigationMode = true;
        win.focusSection = "library";
        win.schemeMenuOpen = false;
        win.sortMenuOpen = false;
        wallGrid.currentIndex = idx;
        win.selectedPath = win.results[idx].path;
        wallGrid.positionViewAtIndex(idx, GridView.Contain);
    }

    function moveSelection(dx, dy) {
        var n = win.results.length;
        if (n === 0)
            return;

        var cols = win.columns;
        var cur = wallGrid.currentIndex;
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

        wallGrid.currentIndex = cur;
        win.selectedPath = win.results[cur].path;
        wallGrid.positionViewAtIndex(cur, GridView.Contain);
    }

    function syncSourceForSelection() {
        var path = win.selectedPath;
        if (path.length === 0) {
            win.selectedSourceIndex = 0;
            return;
        }

        Wallpaper.requestSourceColors(path);

        var saved = win.sourceChoiceByPath[path];
        if (saved !== undefined && saved !== null) {
            win.selectedSourceIndex = saved;
        } else if (path === Wallpaper.currentPath && Wallpaper.currentSourceIndex >= 0) {
            win.selectedSourceIndex = Wallpaper.currentSourceIndex;
        } else {
            win.selectedSourceIndex = 0;
        }
    }

    function selectSourceColor(index, keepFocus) {
        if (index < 0 || index >= win.selectedSourceColors.length)
            return;
        win.selectedSourceIndex = index;
        win.schemeMenuOpen = false;
        win.sortMenuOpen = false;
        if (win.selectedPath.length > 0) {
            var next = {};
            for (var key in win.sourceChoiceByPath)
                next[key] = win.sourceChoiceByPath[key];
            next[win.selectedPath] = index;
            win.sourceChoiceByPath = next;
        }
        if (keepFocus === true) {
            win.navigationMode = true;
            win.focusSection = "source";
            card.forceActiveFocus();
        } else {
            win.enterInsertMode();
        }
    }

    function schemeLabel(value) {
        for (var i = 0; i < win.schemeChoices.length; i++) {
            if (win.schemeChoices[i].value === value)
                return win.schemeChoices[i].label;
        }
        return "Tonal spot";
    }

    function chooseScheme(value, keepFocus) {
        if (!Wallpaper.isScheme(value))
            return;
        var changed = win.selectedScheme !== value;
        win.selectedScheme = value;
        win.schemeMenuOpen = false;
        win.sortMenuOpen = false;
        if (changed && win.selectedPath.length > 0)
            win.applySelected();
        if (keepFocus === true) {
            win.navigationMode = true;
            win.focusSection = "scheme";
            card.forceActiveFocus();
        } else {
            win.enterInsertMode();
        }
    }

    function applySelected() {
        win.schemeMenuOpen = false;
        win.sortMenuOpen = false;
        if (win.selectedPath.length === 0)
            return;
        var idx = win.selectedSourceIndex;
        if (idx < 0 || (win.selectedSourceColors.length > 0 && idx >= win.selectedSourceColors.length))
            idx = 0;
        Wallpaper.apply(win.selectedPath, idx, win.selectedScheme);
    }

    function selectWallpaper(path, index, keepFocus) {
        if (!path)
            return;
        win.schemeMenuOpen = false;
        win.sortMenuOpen = false;
        win.selectedPath = path;
        if (index >= 0)
            wallGrid.currentIndex = index;
        if (keepFocus === true) {
            win.navigationMode = true;
            win.focusSection = "library";
            card.forceActiveFocus();
        } else {
            win.enterInsertMode();
        }
    }

    function selectAndApply(path, index) {
        win.selectWallpaper(path, index);
        win.applySelected();
    }

    function applyRandom(keepFocus) {
        win.schemeMenuOpen = false;
        win.sortMenuOpen = false;
        var pool = win.results.length > 0 ? win.results : Wallpaper.wallpapers;
        var picked = Wallpaper.randomPath(pool);
        if (picked.length === 0)
            return;

        var saved = win.sourceChoiceByPath[picked];
        var idx = (saved !== undefined && saved !== null) ? saved : 0;
        var cached = Wallpaper.cachedSourceColors(picked);
        if (cached.length > 0 && idx >= cached.length)
            idx = 0;

        win.selectedPath = picked;
        win.selectedSourceIndex = idx;
        for (var i = 0; i < win.results.length; i++) {
            if (win.results[i].path === picked) {
                wallGrid.currentIndex = i;
                wallGrid.positionViewAtIndex(i, GridView.Contain);
                break;
            }
        }
        Wallpaper.apply(picked, idx, win.selectedScheme);
        if (keepFocus === true) {
            win.navigationMode = true;
            win.focusSection = "current";
            win.currentButton = 1;
            card.forceActiveFocus();
        } else {
            win.enterInsertMode();
        }
    }

    function activateFocused() {
        if (win.focusSection === "source") {
            if (win.selectedSourceColors.length > 0) {
                win.selectSourceColor(win.selectedSourceIndex, true);
                win.applySelected();
            }
            return;
        }
        if (win.focusSection === "scheme") {
            if (win.schemeMenuOpen) {
                var idx = win.schemeFocusIndex;
                if (idx < 0 || idx >= win.schemeChoices.length)
                    idx = 0;
                win.chooseScheme(win.schemeChoices[idx].value, true);
            } else {
                win.schemeFocusIndex = win.schemeIndex(win.selectedScheme);
                win.schemeMenuOpen = true;
            }
            return;
        }
        if (win.focusSection === "library") {
            if (win.sortMenuOpen) {
                var sortIdx = win.sortFocusIndex;
                if (sortIdx < 0 || sortIdx >= Wallpaper.sortChoices.length)
                    sortIdx = 0;
                win.chooseSort(Wallpaper.sortChoices[sortIdx].value, true);
            } else {
                win.applySelected();
            }
            return;
        }
        if (win.focusSection === "current") {
            if (win.currentButton === 0)
                win.applySelected();
            else
                win.applyRandom(true);
        }
    }

    function moveFocused(dx, dy) {
        if (win.focusSection === "source") {
            var d = dx !== 0 ? dx : (dy > 0 ? 1 : (dy < 0 ? -1 : 0));
            if (d !== 0)
                win.moveSourceColor(d);
            return;
        }
        if (win.focusSection === "scheme") {
            if (win.schemeMenuOpen)
                win.moveSchemeFocus(dx, dy);
            return;
        }
        if (win.focusSection === "library") {
            if (win.sortMenuOpen) {
                var sortDelta = dy !== 0 ? dy : (dx > 0 ? 1 : (dx < 0 ? -1 : 0));
                if (sortDelta !== 0)
                    win.moveSortFocus(sortDelta);
            } else {
                win.moveSelection(dx, dy);
            }
            return;
        }
        if (win.focusSection === "current") {
            var d2 = dx !== 0 ? dx : (dy > 0 ? 1 : (dy < 0 ? -1 : 0));
            if (d2 !== 0)
                win.moveCurrentButton(d2);
        }
    }

    function handleKey(event) {
        var key = event.key;
        var mods = event.modifiers;
        var shift = (mods & Qt.ShiftModifier) !== 0;
        var plainG = key === Qt.Key_G && (mods & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) === 0;

        if (win.pendingG && !plainG) {
            win.pendingG = false;
            ggTimer.stop();
        }

        if (key === Qt.Key_Escape) {
            if (win.sortMenuOpen) {
                win.sortMenuOpen = false;
                return true;
            }
            if (searchInput.activeFocus)
                win.enterNavigationMode();
            else
                win.handleEscape();
            return true;
        }

        if (key === Qt.Key_Tab || key === Qt.Key_Backtab) {
            win.cycleSection((key === Qt.Key_Backtab || shift) ? -1 : 1);
            return true;
        }

        if (win.sortMenuOpen) {
            if (key === Qt.Key_Return || key === Qt.Key_Enter) {
                var activeSort = win.sortFocusIndex;
                if (activeSort < 0 || activeSort >= Wallpaper.sortChoices.length)
                    activeSort = 0;
                win.chooseSort(Wallpaper.sortChoices[activeSort].value, true);
                return true;
            }
            if (key === Qt.Key_J || key === Qt.Key_Down) {
                win.moveSortFocus(1);
                return true;
            }
            if (key === Qt.Key_K || key === Qt.Key_Up) {
                win.moveSortFocus(-1);
                return true;
            }
        }

        if (key === Qt.Key_Return || key === Qt.Key_Enter) {
            if (win.navigationMode)
                win.activateFocused();
            else
                win.applySelected();
            return true;
        }

        if (win.navigationMode) {
            var blocked = mods & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier);
            if (!blocked) {
                if (key === Qt.Key_O) {
                    win.jumpToSection("source");
                    return true;
                }
                if (key === Qt.Key_S) {
                    if (shift) {
                        win.openSortMenu();
                    } else {
                        win.jumpToSection("scheme");
                        win.schemeMenuOpen = true;
                    }
                    return true;
                }
                if (key === Qt.Key_W) {
                    win.jumpToSection("library");
                    return true;
                }
                if (key === Qt.Key_C) {
                    win.jumpToSection("current");
                    return true;
                }
                if (key === Qt.Key_A) {
                    win.applySelected();
                    return true;
                }
                if (key === Qt.Key_R) {
                    if (shift)
                        win.applyRandom(true);
                    else
                        Wallpaper.scan();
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
                if (key === Qt.Key_R) {
                    Wallpaper.scan();
                    return true;
                }
                if (key === Qt.Key_G) {
                    if (shift) {
                        win.pendingG = false;
                        ggTimer.stop();
                        win.selectEdge(true);
                    } else if (win.pendingG) {
                        win.pendingG = false;
                        ggTimer.stop();
                        win.selectEdge(false);
                    } else {
                        win.pendingG = true;
                        ggTimer.restart();
                    }
                    return true;
                }
                if (key === Qt.Key_H || key === Qt.Key_Left) {
                    win.moveFocused(-1, 0);
                    return true;
                }
                if (key === Qt.Key_J || key === Qt.Key_Down) {
                    win.moveFocused(0, 1);
                    return true;
                }
                if (key === Qt.Key_K || key === Qt.Key_Up) {
                    win.moveFocused(0, -1);
                    return true;
                }
                if (key === Qt.Key_L || key === Qt.Key_Right) {
                    win.moveFocused(1, 0);
                    return true;
                }
            }
        }
        return false;
    }

    onResultsChanged: {
        if (win.open)
            Qt.callLater(win.ensureSelection);
    }

    onSelectedPathChanged: win.syncSourceForSelection()

    onSelectedSourceColorsChanged: {
        if (win.selectedSourceColors.length > 0 && win.selectedSourceIndex >= win.selectedSourceColors.length)
            win.selectedSourceIndex = 0;
    }

    onOpenChanged: {
        win.pendingG = false;
        ggTimer.stop();
        revealAnim.run(win.open, win.closeInstant);
        if (win.open) {
            win.query = "";
            win.navigationMode = false;
            win.schemeMenuOpen = false;
            win.sortMenuOpen = false;
            win.focusSection = "library";
            win.currentButton = 0;
            win.selectedScheme = Wallpaper.currentScheme;
            win.schemeFocusIndex = win.schemeIndex(win.selectedScheme);
            win.sortFocusIndex = win.sortIndex(Wallpaper.sortMode);
            searchInput.text = "";
            win.selectedPath = Wallpaper.currentPath;
            win.syncSourceForSelection();
            wallGrid.currentIndex = -1;
            openTimer.restart();
        } else {
            // Keep the visual state frozen while the close animation runs;
            // the open branch resets everything before the next show.
            openTimer.stop();
        }
    }

    Timer {
        id: ggTimer
        interval: 500
        repeat: false
        onTriggered: win.pendingG = false
    }

    Timer {
        id: openTimer
        interval: 70
        repeat: false
        onTriggered: {
            if (!win.open)
                return;
            win.ensureSelection();
            if (wallGrid.currentIndex >= 0)
                wallGrid.positionViewAtIndex(wallGrid.currentIndex, GridView.Center);
            win.enterInsertMode();
        }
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
    WlrLayershell.namespace: "nshell-wallpaper-panel"

    PanelReveal {
        id: revealAnim
        panel: win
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

        color: Theme.panelBg
        border.width: 1
        border.color: Qt.alpha(Theme.accent, 0.35)
        opacity: win.reveal
        scale: Theme.panelScaleFrom + (1 - Theme.panelScaleFrom) * win.reveal
        transformOrigin: Item.Center
        focus: win.open
        clip: true

        x: win.centered ? Math.round((win.width - width) / 2) : Math.round(Math.max(6, Math.min(win.width - width - 6, (win.width - width) / 2)))
        y: win.centered ? Math.round((win.height - height) / 2) + Theme.panelSlide * (1 - win.reveal) : Math.round(win.barBottom + 8 + Theme.panelSlide * (1 - win.reveal))

        Keys.onPressed: function (event) {
            if (win.handleKey(event))
                event.accepted = true;
        }

        MouseArea {
            anchors.fill: parent
            onClicked: {
                win.schemeMenuOpen = false;
                win.sortMenuOpen = false;
                if (win.open)
                    win.enterInsertMode();
            }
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

                    IconText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "wallpaper"
                        font.pixelSize: 18
                        fill: 1
                        color: Theme.accent
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "WALLPAPER"
                        color: Theme.textSoft
                        font.family: Theme.mono
                        font.pixelSize: 14
                        font.letterSpacing: 2
                        font.weight: Font.Medium
                        renderType: Text.NativeRendering
                    }
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 26
                    spacing: 6

                    // status pill
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: statusRow.implicitWidth + 16
                        height: 22
                        radius: 11
                        color: Wallpaper.error !== "" ? Qt.alpha(Theme.urgent, 0.12) : Qt.alpha(Theme.accent, 0.10)
                        border.width: 1
                        border.color: Wallpaper.error !== "" ? Qt.alpha(Theme.urgent, 0.45) : Qt.alpha(Theme.accent, 0.28)

                        Row {
                            id: statusRow
                            anchors.centerIn: parent
                            spacing: 5

                            Item {
                                width: 8
                                height: 8
                                anchors.verticalCenter: parent.verticalCenter

                                Rectangle {
                                    anchors.centerIn: parent
                                    width: 6
                                    height: 6
                                    radius: 3
                                    visible: !Wallpaper.applying
                                    color: Wallpaper.error !== "" ? Theme.urgent : Theme.accent
                                }

                                IconText {
                                    visible: Wallpaper.applying
                                    anchors.centerIn: parent
                                    text: "sync"
                                    font.pixelSize: 11
                                    color: Theme.accent

                                    NumberAnimation on rotation {
                                        from: 0
                                        to: 360
                                        duration: 900
                                        loops: Animation.Infinite
                                        running: Wallpaper.applying
                                    }
                                }
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: Wallpaper.applying ? "APPLYING" : (Wallpaper.error !== "" ? "FAILED" : "LIVE")
                                color: Wallpaper.error !== "" ? Theme.urgent : Theme.accent
                                font.family: Theme.mono
                                font.pixelSize: 9
                                font.letterSpacing: 1
                                renderType: Text.NativeRendering
                            }
                        }
                    }

                    // search filter
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 190
                        height: 26
                        radius: 6
                        color: Theme.controlBg
                        border.width: 1
                        border.color: searchInput.activeFocus ? Qt.alpha(Theme.accent, 0.55) : Qt.alpha(Theme.accent, 0.2)

                        Behavior on border.color {

                            enabled: win.open
                            ColorAnimation {
                                duration: Theme.durHover
                            }
                        }

                        IconText {
                            id: searchIcon
                            anchors.left: parent.left
                            anchors.leftMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            text: "search"
                            font.pixelSize: 13
                            color: searchInput.activeFocus ? Theme.accent : Theme.subtextSoft
                        }

                        Text {
                            anchors.left: searchInput.left
                            anchors.right: searchInput.right
                            anchors.verticalCenter: searchInput.verticalCenter
                            visible: searchInput.text.length === 0
                            text: "Filter wallpapers…"
                            color: Qt.alpha(Theme.subtext, 0.65)
                            font.family: Theme.mono
                            font.pixelSize: 11
                            elide: Text.ElideRight
                            renderType: Text.NativeRendering
                        }

                        TextInput {
                            id: searchInput
                            anchors.left: searchIcon.right
                            anchors.leftMargin: 6
                            anchors.right: parent.right
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            height: 22
                            color: Theme.textSoft
                            selectionColor: Theme.accent
                            selectedTextColor: Theme.bg
                            font.family: Theme.mono
                            font.pixelSize: 11
                            renderType: Text.NativeRendering
                            clip: true
                            selectByMouse: true
                            verticalAlignment: TextInput.AlignVCenter

                            onTextChanged: {
                                if (win.query !== searchInput.text)
                                    win.query = searchInput.text;
                            }

                            Keys.onPressed: function (event) {
                                if (win.handleKey(event))
                                    event.accepted = true;
                            }
                        }
                    }

                    // refresh library
                    Item {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 26
                        height: 26

                        IconText {
                            anchors.centerIn: parent
                            text: "refresh"
                            font.pixelSize: 15
                            color: refreshMouse.containsMouse ? Theme.accent : Theme.subtextSoft

                            NumberAnimation on rotation {
                                from: 0
                                to: 360
                                duration: 900
                                loops: Animation.Infinite
                                running: Wallpaper.scanning
                            }
                        }

                        MouseArea {
                            id: refreshMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Wallpaper.scan()
                        }
                    }

                    // close
                    Item {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 22
                        height: 22

                        IconText {
                            anchors.centerIn: parent
                            text: "close"
                            font.pixelSize: 14
                            color: closeMouse.containsMouse ? Theme.urgent : Theme.subtextSoft

                            Behavior on color {

                                enabled: win.open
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
                            onClicked: win.close()
                        }
                    }
                }
            }

            // Rectangle {
            //     width: parent.width
            //     height: 1
            //     color: Qt.alpha(Theme.accent, 0.18)
            // }

            // ── hero preview ────────────────────────────────────────
            Rectangle {
                id: previewCard
                width: parent.width
                height: 184
                radius: 10
                color: Theme.controlBg
                border.width: 1
                readonly property bool sectionFocused: win.navigationMode && win.focusSection === "current"
                border.color: sectionFocused ? Qt.alpha(Theme.accent, 0.55) : Qt.alpha(Theme.accent, 0.2)

                Behavior on border.color {

                    enabled: win.open
                    ColorAnimation {
                        duration: Theme.durHover
                    }
                }

                ClippingRectangle {
                    id: previewBox
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    anchors.top: parent.top
                    anchors.topMargin: 10
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 10
                    width: 280
                    radius: 8
                    color: Theme.bg
                    // border.width: 1
                    // border.color: Qt.alpha(Theme.accent, 0.25)

                    WallpaperPreview {
                        id: preview
                        anchors.fill: parent
                        path: win.selectedPath
                    }

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: 46
                        gradient: Gradient {
                            GradientStop {
                                position: 0.0
                                color: "transparent"
                            }
                            GradientStop {
                                position: 1.0
                                color: Qt.alpha("#000000", 0.5)
                            }
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        visible: win.selectedApplying
                        color: Qt.alpha("#000000", 0.46)

                        Column {
                            anchors.centerIn: parent
                            spacing: 6

                            Item {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 26
                                height: 26

                                IconText {
                                    anchors.centerIn: parent
                                    text: "sync"
                                    font.pixelSize: 24
                                    color: Theme.accent

                                    NumberAnimation on rotation {
                                        from: 0
                                        to: 360
                                        duration: 900
                                        loops: Animation.Infinite
                                        running: win.selectedApplying
                                    }
                                }
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: "Applying…"
                                color: Theme.textSoft
                                font.family: Theme.mono
                                font.pixelSize: 11
                                renderType: Text.NativeRendering
                            }
                        }
                    }
                }

                Column {
                    anchors.left: previewBox.right
                    anchors.leftMargin: 16
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.top: parent.top
                    anchors.topMargin: 10
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 10
                    spacing: 6

                    Item {
                        width: parent.width
                        height: 24

                        Text {
                            anchors.left: parent.left
                            anchors.right: currentPill.visible ? currentPill.left : parent.right
                            anchors.rightMargin: currentPill.visible ? 8 : 0
                            anchors.verticalCenter: parent.verticalCenter
                            text: win.selectedName
                            color: Theme.textSoft
                            font.family: Theme.mono
                            font.pixelSize: 16
                            font.weight: Font.Medium
                            elide: Text.ElideRight
                            renderType: Text.NativeRendering
                        }

                        Rectangle {
                            id: currentPill
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            visible: Wallpaper.currentPath === win.selectedPath && win.selectedPath.length > 0
                            width: currentPillContent.implicitWidth + 14
                            height: 20
                            radius: 5
                            color: Qt.alpha(Theme.accent, 0.16)
                            border.width: 1
                            border.color: Qt.alpha(Theme.accent, 0.5)

                            Row {
                                id: currentPillContent
                                anchors.centerIn: parent
                                spacing: 4

                                IconText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "check"
                                    font.pixelSize: 11
                                    color: Theme.accent
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "CURRENT"
                                    color: Theme.accent
                                    font.family: Theme.mono
                                    font.pixelSize: 9
                                    font.letterSpacing: 1
                                    renderType: Text.NativeRendering
                                }
                            }
                        }
                    }

                    Text {
                        width: parent.width
                        text: win.selectedMeta
                        color: Theme.subtextSoft
                        font.family: Theme.mono
                        font.pixelSize: 11
                        elide: Text.ElideRight
                        renderType: Text.NativeRendering
                    }

                    Column {
                        width: parent.width
                        spacing: 5

                        Row {
                            spacing: 6

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "SHELL PALETTE"
                                color: Theme.subtextSoft
                                font.family: Theme.mono
                                font.pixelSize: 10
                                font.letterSpacing: 1
                                renderType: Text.NativeRendering
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "· matugen"
                                color: Qt.alpha(Theme.subtext, 0.55)
                                font.family: Theme.mono
                                font.pixelSize: 10
                                renderType: Text.NativeRendering
                            }
                        }

                        Row {
                            spacing: 6

                            Repeater {
                                model: win.paletteSwatches

                                delegate: Rectangle {
                                    id: swatch
                                    required property var modelData

                                    width: 26
                                    height: 26
                                    radius: 6
                                    color: swatch.modelData.color
                                    border.width: 1
                                    border.color: Qt.alpha(Theme.accent, 0.3)

                                    Behavior on color {

                                        enabled: win.open
                                        ColorAnimation {
                                            duration: 420
                                            easing.type: Easing.OutCubic
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Row {
                        width: parent.width
                        spacing: 8

                        Rectangle {
                            id: applyButton
                            width: 164
                            height: 32
                            radius: 7
                            readonly property bool focused: win.navigationMode && win.focusSection === "current" && win.currentButton === 0
                            color: !win.selectedApplying && (applyMouse.containsMouse || focused) ? Qt.alpha(Theme.accent, 0.26) : Qt.alpha(Theme.accent, 0.16)
                            border.width: 1
                            border.color: Qt.alpha(Theme.accent, focused ? 0.8 : (win.selectedApplying ? 0.25 : 0.5))
                            opacity: win.selectedApplying ? 0.65 : 1

                            Behavior on color {

                                enabled: win.open
                                ColorAnimation {
                                    duration: Theme.durHover
                                }
                            }

                            Row {
                                anchors.centerIn: parent
                                spacing: 6

                                IconText {
                                    id: applyIcon
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: win.selectedApplying ? "sync" : "check"
                                    font.pixelSize: 15
                                    color: Theme.accent

                                    rotation: 0

                                    RotationAnimator on rotation {
                                        from: 0
                                        to: 360
                                        duration: 900
                                        loops: Animation.Infinite
                                        running: win.selectedApplying

                                        onRunningChanged: {
                                            if (!running)
                                                applyIcon.rotation = 0;
                                        }
                                    }
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: win.selectedApplying ? "Applying…" : "Apply wallpaper"
                                    color: Theme.accent
                                    font.family: Theme.mono
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                    renderType: Text.NativeRendering
                                }
                            }

                            MouseArea {
                                id: applyMouse
                                anchors.fill: parent
                                enabled: !win.selectedApplying
                                hoverEnabled: true
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: win.applySelected()
                            }
                        }

                        Rectangle {
                            id: randomButton
                            width: 118
                            height: 32
                            radius: 7
                            readonly property bool focused: win.navigationMode && win.focusSection === "current" && win.currentButton === 1
                            color: (randomMouse.containsMouse || focused) ? Theme.controlBgHover : Qt.alpha(Theme.bg, .5)
                            border.width: 1
                            border.color: (randomMouse.containsMouse || focused) ? Qt.alpha(Theme.accent, 0.6) : Qt.alpha(Theme.accent, 0.2)

                            Behavior on color {

                                enabled: win.open
                                ColorAnimation {
                                    duration: Theme.durHover
                                }
                            }

                            Row {
                                anchors.centerIn: parent
                                spacing: 6

                                IconText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "shuffle"
                                    font.pixelSize: 15
                                    color: Theme.accent
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Random"
                                    color: Theme.textSoft
                                    font.family: Theme.mono
                                    font.pixelSize: 11
                                    renderType: Text.NativeRendering
                                }
                            }

                            MouseArea {
                                id: randomMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.applyRandom()
                            }
                        }
                    }

                    Text {
                        width: parent.width
                        text: win.statusLine
                        color: Wallpaper.error !== "" ? Theme.urgent : (win.selectedApplying ? Theme.accent : Qt.alpha(Theme.subtext, 0.8))
                        font.family: Theme.mono
                        font.pixelSize: 10
                        elide: Text.ElideRight
                        renderType: Text.NativeRendering
                    }
                }
            }

            // ── source color chooser ────────────────────────────────
            Rectangle {
                id: sourceCard

                width: parent.width
                height: 112
                radius: 10
                color: Theme.controlBg
                border.width: 1
                readonly property bool sectionFocused: win.navigationMode && win.focusSection === "source"
                border.color: sectionFocused ? Qt.alpha(Theme.accent, 0.55) : Qt.alpha(Theme.accent, 0.2)
                z: win.schemeMenuOpen ? 20 : 0

                Behavior on border.color {

                    enabled: win.open
                    ColorAnimation {
                        duration: Theme.durHover
                    }
                }

                Item {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    anchors.topMargin: 9
                    anchors.bottomMargin: 9

                    Item {
                        id: sourceHeader
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        height: 16

                        Row {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "SOURCE COLOR"
                                color: Theme.subtextSoft
                                font.family: Theme.mono
                                font.pixelSize: 10
                                font.letterSpacing: 1
                                renderType: Text.NativeRendering
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "· click to apply"
                                color: Qt.alpha(Theme.subtext, 0.55)
                                font.family: Theme.mono
                                font.pixelSize: 10
                                renderType: Text.NativeRendering
                            }
                        }

                        Text {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            visible: win.selectedSourceColors.length > 0 && !win.sourceLoading
                            text: win.selectedSourceHex.length > 0 ? win.selectedSourceHex.toUpperCase() : ""
                            color: Theme.accent
                            font.family: Theme.mono
                            font.pixelSize: 10
                            font.weight: Font.Medium
                            renderType: Text.NativeRendering
                        }
                    }

                    Row {
                        id: sourceRow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: sourceHeader.bottom
                        anchors.topMargin: 8
                        height: 38
                        spacing: 8
                        visible: !win.sourceLoading && win.selectedSourceColors.length > 0

                        Repeater {
                            model: win.selectedSourceColors

                            delegate: Rectangle {
                                id: sourceSwatch
                                required property var modelData
                                required property int index

                                readonly property string hex: String(sourceSwatch.modelData || "")
                                readonly property bool selected: win.selectedSourceIndex === sourceSwatch.index
                                readonly property bool hovered: sourceMouse.containsMouse

                                width: Math.min(128, Math.max(48, Math.floor((sourceRow.width - sourceRow.spacing * Math.max(0, win.selectedSourceColors.length - 1)) / Math.max(1, win.selectedSourceColors.length))))
                                height: 38
                                radius: 8
                                color: sourceSwatch.selected ? Qt.alpha(Theme.accent, 0.16) : (sourceSwatch.hovered ? Theme.controlBgHover : Qt.alpha(Theme.bg, .5))
                                border.width: sourceSwatch.selected ? 2 : 1
                                border.color: sourceSwatch.selected ? Theme.accent : (sourceSwatch.hovered ? Qt.alpha(Theme.accent, 0.5) : Qt.alpha(Theme.accent, 0.18))
                                scale: sourceSwatch.hovered ? 1.03 : 1.0

                                Behavior on color {

                                    enabled: win.open
                                    ColorAnimation {
                                        duration: Theme.durHover
                                    }
                                }

                                Behavior on border.color {

                                    enabled: win.open
                                    ColorAnimation {
                                        duration: Theme.durHover
                                    }
                                }

                                Behavior on scale {

                                    enabled: win.open
                                    NumberAnimation {
                                        duration: Theme.durHover
                                        easing.type: Easing.OutCubic
                                    }
                                }

                                Row {
                                    anchors.centerIn: parent
                                    spacing: 6

                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 20
                                        height: 20
                                        radius: 6
                                        color: sourceSwatch.hex
                                        border.width: 1
                                        border.color: Qt.alpha(Theme.bg, 0.35)

                                        IconText {
                                            anchors.centerIn: parent
                                            visible: sourceSwatch.selected
                                            text: "check"
                                            font.pixelSize: 12
                                            color: {
                                                var c = sourceSwatch.hex;
                                                if (c.length < 7)
                                                    return "#ffffff";
                                                var r = parseInt(c.substr(1, 2), 16) / 255;
                                                var g = parseInt(c.substr(3, 2), 16) / 255;
                                                var b = parseInt(c.substr(5, 2), 16) / 255;
                                                return (0.2126 * r + 0.7152 * g + 0.0722 * b) > 0.55 ? "#141318" : "#ffffff";
                                            }
                                        }
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: sourceSwatch.hex.toUpperCase()
                                        color: sourceSwatch.selected ? Theme.accent : Theme.textSoft
                                        font.family: Theme.mono
                                        font.pixelSize: 10
                                        font.weight: sourceSwatch.selected ? Font.Medium : Font.Normal
                                        renderType: Text.NativeRendering
                                    }
                                }

                                MouseArea {
                                    id: sourceMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        win.selectSourceColor(sourceSwatch.index);
                                        win.applySelected();
                                    }
                                }
                            }
                        }
                    }

                    Row {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: sourceHeader.bottom
                        anchors.topMargin: 8
                        height: 38
                        spacing: 8
                        visible: win.sourceLoading

                        Repeater {
                            model: 4

                            delegate: Rectangle {
                                required property int index

                                width: Math.min(128, Math.max(48, Math.floor((sourceRow.width - sourceRow.spacing * 3) / 4)))
                                height: 38
                                radius: 8
                                color: Theme.bg
                                border.width: 1
                                border.color: Qt.alpha(Theme.accent, 0.12)
                                opacity: 0.35

                                SequentialAnimation on opacity {
                                    loops: Animation.Infinite
                                    running: win.sourceLoading
                                    NumberAnimation {
                                        from: 0.3
                                        to: 0.85
                                        duration: 650
                                        easing.type: Easing.InOutSine
                                    }
                                    NumberAnimation {
                                        from: 0.85
                                        to: 0.3
                                        duration: 650
                                        easing.type: Easing.InOutSine
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        anchors.left: parent.left
                        anchors.top: sourceHeader.bottom
                        anchors.topMargin: 8
                        height: 38
                        verticalAlignment: Text.AlignVCenter
                        visible: !win.sourceLoading && win.selectedSourceColors.length === 0
                        text: win.selectedPath.length > 0 ? "No source colors extracted for this image" : "Select a wallpaper to inspect its source colors"
                        color: Qt.alpha(Theme.subtext, 0.7)
                        font.family: Theme.mono
                        font.pixelSize: 11
                        renderType: Text.NativeRendering
                    }

                    Item {
                        id: schemeRow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: sourceRow.bottom
                        anchors.topMargin: 8
                        height: 24

                        Text {
                            id: schemeLabelText
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            text: "SCHEME"
                            color: Theme.subtextSoft
                            font.family: Theme.mono
                            font.pixelSize: 10
                            font.letterSpacing: 1
                            renderType: Text.NativeRendering
                        }

                        Rectangle {
                            id: schemeButton
                            anchors.left: schemeLabelText.right
                            anchors.leftMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            width: 194
                            height: 24
                            radius: 6
                            readonly property bool focused: win.navigationMode && win.focusSection === "scheme"
                            color: win.schemeMenuOpen || schemeMouse.containsMouse || focused ? Theme.controlBgHover : Qt.alpha(Theme.bg, .5)
                            border.width: 1
                            border.color: focused || win.schemeMenuOpen ? Qt.alpha(Theme.accent, 0.55) : (schemeMouse.containsMouse ? Qt.alpha(Theme.accent, 0.35) : Qt.alpha(Theme.accent, 0.2))

                            Behavior on color {

                                enabled: win.open
                                ColorAnimation {
                                    duration: Theme.durHover
                                }
                            }

                            Behavior on border.color {

                                enabled: win.open
                                ColorAnimation {
                                    duration: Theme.durHover
                                }
                            }

                            Row {
                                anchors.left: parent.left
                                anchors.leftMargin: 8
                                anchors.right: parent.right
                                anchors.rightMargin: 6
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 4

                                Text {
                                    width: parent.width - schemeChevron.width - parent.spacing
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: win.schemeLabel(win.selectedScheme)
                                    color: Theme.textSoft
                                    font.family: Theme.mono
                                    font.pixelSize: 10
                                    elide: Text.ElideRight
                                    renderType: Text.NativeRendering
                                }

                                IconText {
                                    id: schemeChevron
                                    text: win.schemeMenuOpen ? "expand_less" : "expand_more"
                                    font.pixelSize: 13
                                    color: Theme.accent
                                }
                            }

                            MouseArea {
                                id: schemeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    win.sortMenuOpen = false;
                                    win.schemeMenuOpen = !win.schemeMenuOpen;
                                }
                            }
                        }

                        Rectangle {
                            id: schemeMenu
                            visible: win.schemeMenuOpen
                            readonly property int rows: Math.ceil(win.schemeChoices.length / 2)
                            z: 30
                            x: schemeButton.x
                            y: schemeButton.height + 4
                            width: Math.max(200, Math.min(360, schemeRow.width - schemeButton.x))
                            height: rows * 24 + Math.max(0, rows - 1) * 4 + 12
                            radius: 8
                            color: Qt.alpha(Theme.bg, .94)
                            border.width: 1
                            border.color: Qt.alpha(Theme.accent, 0.32)

                            Grid {
                                id: schemeGrid
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 6
                                columns: 2
                                spacing: 4

                                Repeater {
                                    model: win.schemeChoices

                                    delegate: Rectangle {
                                        id: schemeItem
                                        required property var modelData
                                        required property int index

                                        readonly property bool selected: win.selectedScheme === schemeItem.modelData.value
                                        readonly property bool focused: win.navigationMode && win.focusSection === "scheme" && win.schemeMenuOpen && win.schemeFocusIndex === schemeItem.index
                                        readonly property bool hovered: schemeItemMouse.containsMouse || schemeItem.focused

                                        width: (schemeGrid.width - schemeGrid.spacing) / 2
                                        height: 24
                                        radius: 5
                                        color: schemeItem.selected ? Qt.alpha(Theme.accent, 0.16) : (schemeItem.hovered ? Theme.controlBgHover : "transparent")
                                        border.width: schemeItem.selected || schemeItem.focused ? 1 : 0
                                        border.color: schemeItem.focused ? Qt.alpha(Theme.accent, 0.85) : (schemeItem.selected ? Qt.alpha(Theme.accent, 0.45) : "transparent")

                                        Text {
                                            anchors.left: parent.left
                                            anchors.leftMargin: 8
                                            anchors.right: parent.right
                                            anchors.rightMargin: 8
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: schemeItem.modelData.label
                                            color: (schemeItem.selected || schemeItem.focused) ? Theme.accent : Theme.textSoft
                                            font.family: Theme.mono
                                            font.pixelSize: 10
                                            font.weight: (schemeItem.selected || schemeItem.focused) ? Font.Medium : Font.Normal
                                            elide: Text.ElideRight
                                            renderType: Text.NativeRendering
                                        }

                                        MouseArea {
                                            id: schemeItemMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: win.chooseScheme(schemeItem.modelData.value)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Rectangle {
            //     width: parent.width
            //     height: 1
            //     color: Qt.alpha(Theme.accent, 0.18)
            // }

            // ── library section ────────────────────────────────────
            Rectangle {
                width: parent.width
                height: libraryHeader.height + 10 + libraryGrid.height
                radius: 10
                color: "transparent"
                // border.width: 1
                readonly property bool sectionFocused: win.navigationMode && win.focusSection === "library"
                // border.color: sectionFocused ? Qt.alpha(Theme.accent, 0.55) : Qt.alpha(Theme.accent, 0.2)

                Behavior on border.color {

                    enabled: win.open
                    ColorAnimation {
                        duration: Theme.durHover
                    }
                }

                // ── library header ──────────────────────────────────────
                Item {
                    id: libraryHeader
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.leftMargin: 2
                    anchors.rightMargin: 2
                    height: 20
                    z: win.sortMenuOpen ? 30 : 0

                    Row {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "LIBRARY"
                            color: Theme.subtextSoft
                            font.family: Theme.mono
                            font.pixelSize: 10
                            font.letterSpacing: 1
                            renderType: Text.NativeRendering
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: win.panelWidth > 620
                            text: "click to select · double-click to apply"
                            color: Qt.alpha(Theme.subtext, 0.55)
                            font.family: Theme.mono
                            font.pixelSize: 10
                            renderType: Text.NativeRendering
                        }
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 10

                        Rectangle {
                            id: sortButton
                            anchors.verticalCenter: parent.verticalCenter
                            width: sortButtonRow.implicitWidth + 16
                            height: 20
                            radius: 5
                            color: win.sortMenuOpen || sortMouse.containsMouse ? Theme.controlBgHover : Qt.alpha(Theme.bg, .5)
                            border.width: 1
                            border.color: win.sortMenuOpen || sortMouse.containsMouse ? Qt.alpha(Theme.accent, 0.55) : Qt.alpha(Theme.accent, 0.2)

                            Behavior on color {
                                enabled: win.open
                                ColorAnimation {
                                    duration: Theme.durHover
                                }
                            }

                            Behavior on border.color {
                                enabled: win.open
                                ColorAnimation {
                                    duration: Theme.durHover
                                }
                            }

                            Row {
                                id: sortButtonRow
                                anchors.centerIn: parent
                                spacing: 4

                                IconText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "sort"
                                    font.pixelSize: 12
                                    color: win.sortMenuOpen || sortMouse.containsMouse ? Theme.accent : Theme.subtextSoft
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "SORT: " + Wallpaper.sortLabel(Wallpaper.sortMode).toUpperCase()
                                    color: win.sortMenuOpen || sortMouse.containsMouse ? Theme.accent : Theme.textSoft
                                    font.family: Theme.mono
                                    font.pixelSize: 9
                                    font.letterSpacing: 0.5
                                    renderType: Text.NativeRendering
                                }

                                IconText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: win.sortMenuOpen ? "expand_less" : "expand_more"
                                    font.pixelSize: 12
                                    color: Theme.accent
                                }
                            }

                            MouseArea {
                                id: sortMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.toggleSortMenu()
                            }

                            Rectangle {
                                id: sortMenu
                                visible: win.sortMenuOpen
                                readonly property int itemHeight: 24
                                readonly property int itemGap: 3
                                width: 176
                                height: Wallpaper.sortChoices.length * itemHeight + Math.max(0, Wallpaper.sortChoices.length - 1) * itemGap + 12
                                x: parent.width - width
                                y: parent.height + 4
                                radius: 8
                                color: Qt.alpha(Theme.bg, .96)
                                border.width: 1
                                border.color: Qt.alpha(Theme.accent, 0.32)

                                MouseArea {
                                    anchors.fill: parent
                                    acceptedButtons: Qt.LeftButton
                                    onPressed: function (mouse) {
                                        mouse.accepted = true;
                                    }
                                }

                                Column {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.margins: 6
                                    spacing: 3

                                    Repeater {
                                        model: Wallpaper.sortChoices

                                        delegate: Rectangle {
                                            id: sortItem
                                            required property var modelData
                                            required property int index
                                            readonly property bool selected: Wallpaper.sortMode === sortItem.modelData.value
                                            readonly property bool focused: win.sortMenuOpen && win.sortFocusIndex === sortItem.index
                                            readonly property bool hovered: sortItemMouse.containsMouse || sortItem.focused

                                            width: parent.width
                                            height: 24
                                            radius: 5
                                            color: sortItem.selected ? Qt.alpha(Theme.accent, 0.16) : (sortItem.hovered ? Theme.controlBgHover : "transparent")
                                            border.width: sortItem.selected || sortItem.focused ? 1 : 0
                                            border.color: sortItem.focused ? Qt.alpha(Theme.accent, 0.85) : Qt.alpha(Theme.accent, 0.45)

                                            Row {
                                                anchors.left: parent.left
                                                anchors.leftMargin: 8
                                                anchors.right: parent.right
                                                anchors.rightMargin: 8
                                                anchors.verticalCenter: parent.verticalCenter
                                                spacing: 6

                                                Item {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    width: 12
                                                    height: 12

                                                    IconText {
                                                        anchors.centerIn: parent
                                                        visible: sortItem.selected
                                                        text: "check"
                                                        font.pixelSize: 12
                                                        color: Theme.accent
                                                    }
                                                }

                                                Text {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    text: sortItem.modelData.label
                                                    color: sortItem.selected || sortItem.focused ? Theme.accent : Theme.textSoft
                                                    font.family: Theme.mono
                                                    font.pixelSize: 10
                                                    elide: Text.ElideRight
                                                    renderType: Text.NativeRendering
                                                }
                                            }

                                            MouseArea {
                                                id: sortItemMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: win.chooseSort(sortItem.modelData.value, false)
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: win.resultCount === Wallpaper.wallpapers.length ? (Wallpaper.wallpapers.length + (Wallpaper.wallpapers.length === 1 ? " wallpaper" : " wallpapers")) : (win.resultCount + " of " + Wallpaper.wallpapers.length + " wallpapers")
                            color: Qt.alpha(Theme.subtext, 0.7)
                            font.family: Theme.mono
                            font.pixelSize: 10
                            renderType: Text.NativeRendering
                        }
                    }
                }

                // ── wallpaper grid ──────────────────────────────────────
                Item {
                    id: libraryGrid
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: libraryHeader.bottom
                    anchors.topMargin: 10
                    anchors.leftMargin: 2
                    anchors.rightMargin: 2
                    height: win.gridHeight
                    clip: true

                    Behavior on height {
                        enabled: win.open && win.reveal >= 0.999
                        NumberAnimation {
                            duration: Theme.anim
                            easing.type: Theme.easeOut
                        }
                    }

                    GridView {
                        id: wallGrid
                        anchors.fill: parent
                        anchors.rightMargin: win.scrollGutter
                        cellWidth: width / win.columns
                        cellHeight: win.cellHeight
                        clip: true
                        interactive: true
                        boundsBehavior: Flickable.StopAtBounds
                        model: win.results
                        currentIndex: -1
                        highlightFollowsCurrentItem: false
                        cacheBuffer: 360

                        // Accumulated wheel destination so rapid notches stack
                        // while the content is still animating toward the last one.
                        property real scrollTargetY: 0
                        property bool wheelScrolling: false

                        Behavior on contentY {
                            enabled: win.open && wallGrid.wheelScrolling && !wallGrid.dragging && !wallGrid.flicking
                            NumberAnimation {
                                id: wallScrollAnim
                                duration: 280
                                easing.type: Easing.OutCubic
                                onStopped: {
                                    wallGrid.scrollTargetY = wallGrid.contentY;
                                    wallGrid.wheelScrolling = false;
                                }
                            }
                        }

                        onContentYChanged: {
                            if (!wallScrollAnim.running)
                                wallGrid.scrollTargetY = wallGrid.contentY;
                        }

                        onDraggingChanged: {
                            if (wallGrid.dragging) {
                                wallGrid.wheelScrolling = false;
                                wallScrollAnim.stop();
                                wallGrid.scrollTargetY = wallGrid.contentY;
                            }
                        }

                        onFlickingChanged: {
                            if (wallGrid.flicking) {
                                wallGrid.wheelScrolling = false;
                                wallScrollAnim.stop();
                                wallGrid.scrollTargetY = wallGrid.contentY;
                            }
                        }

                        WheelHandler {
                            id: wallWheel
                            enabled: wallGrid.contentHeight > wallGrid.height
                            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad

                            // Mouse wheel: rows added per 120-unit notch.
                            // Touchpad: gain applied to pixelDelta (when the
                            // compositor provides it) or to continuous angleDelta.
                            readonly property real rowsPerNotch: 5.0
                            readonly property real pixelGain: 5.5

                            onWheel: function (event) {
                                var pixel = event.pixelDelta.y;
                                var angle = event.angleDelta.y;
                                if (pixel === 0 && angle === 0)
                                    return;
                                var delta = pixel !== 0 ? pixel * wallWheel.pixelGain : (angle / 120) * wallGrid.cellHeight * wallWheel.rowsPerNotch;
                                if (delta === 0)
                                    return;

                                var maxY = Math.max(0, wallGrid.contentHeight - wallGrid.height);
                                var currentPos = wallScrollAnim.running ? wallGrid.scrollTargetY : wallGrid.contentY;
                                var next = Math.max(0, Math.min(maxY, currentPos - delta));

                                event.accepted = true;
                                if (Math.abs(next - currentPos) < 0.01)
                                    return;

                                wallGrid.wheelScrolling = true;
                                wallGrid.scrollTargetY = next;
                                wallGrid.contentY = next;
                            }
                        }

                        delegate: Item {
                            id: wallCell
                            required property var modelData
                            required property int index

                            readonly property bool selected: win.selectedPath === wallCell.modelData.path
                            readonly property bool current: Wallpaper.currentPath === wallCell.modelData.path
                            readonly property bool applyingThis: Wallpaper.applying && Wallpaper.applyingPath === wallCell.modelData.path
                            readonly property bool hovered: thumbMouse.containsMouse

                            width: wallGrid.cellWidth
                            height: wallGrid.cellHeight
                            z: wallCell.selected || wallCell.hovered ? 1 : 0

                            ClippingRectangle {
                                anchors.fill: parent
                                anchors.margins: 4
                                radius: 8
                                color: Theme.surface
                                scale: wallCell.hovered ? 1.025 : 1.0
                                transformOrigin: Item.Center

                                Behavior on scale {

                                    enabled: win.open
                                    NumberAnimation {
                                        duration: Theme.durHover
                                        easing.type: Easing.OutCubic
                                    }
                                }

                                Image {
                                    id: thumbImage
                                    anchors.fill: parent
                                    source: Wallpaper.mediaUrl(wallCell.modelData.path)
                                    sourceSize.width: 360
                                    sourceSize.height: 210
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    cache: true
                                    smooth: true
                                    opacity: status === Image.Ready ? 1 : 0

                                    Behavior on opacity {
                                        NumberAnimation {
                                            duration: 220
                                            easing.type: Easing.OutCubic
                                        }
                                    }
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: thumbImage.status !== Image.Ready
                                    text: "image"
                                    color: Qt.alpha(Theme.subtext, 0.35)
                                    font.family: Theme.material
                                    font.pixelSize: 26
                                    renderType: Text.QtRendering
                                    font.variableAxes: ({
                                            "FILL": 0
                                        })
                                }

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    height: parent.height * 0.52
                                    gradient: Gradient {
                                        GradientStop {
                                            position: 0.0
                                            color: "transparent"
                                        }
                                        GradientStop {
                                            position: 1.0
                                            color: Qt.alpha("#000000", 0.82)
                                        }
                                    }
                                }

                                Text {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    anchors.bottomMargin: 6
                                    text: wallCell.modelData.name
                                    color: "#f4f2f8"
                                    font.family: Theme.mono
                                    font.pixelSize: 10
                                    elide: Text.ElideRight
                                    renderType: Text.NativeRendering
                                    maximumLineCount: 1
                                }
                            }

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 4
                                radius: 8
                                color: "transparent"
                                border.width: wallCell.selected ? 2 : 1
                                border.color: wallCell.selected ? Theme.accent : (wallCell.hovered ? Qt.alpha(Theme.accent, 0.55) : Qt.alpha(Theme.accent, 0.14))

                                Behavior on border.color {

                                    enabled: win.open
                                    ColorAnimation {
                                        duration: Theme.durHover
                                    }
                                }
                            }

                            Rectangle {
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.topMargin: 9
                                anchors.rightMargin: 9
                                width: 19
                                height: 19
                                radius: 9.5
                                visible: wallCell.current
                                color: Theme.accent
                                border.width: 1
                                border.color: Qt.alpha(Theme.bg, 0.35)

                                IconText {
                                    anchors.centerIn: parent
                                    text: "check"
                                    font.pixelSize: 12
                                    color: Theme.bg
                                }
                            }

                            Rectangle {
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.topMargin: 9
                                anchors.leftMargin: 9
                                width: 21
                                height: 21
                                radius: 10.5
                                visible: wallCell.applyingThis
                                color: Qt.alpha(Theme.bg, 0.78)
                                border.width: 1
                                border.color: Qt.alpha(Theme.accent, 0.65)

                                IconText {
                                    anchors.centerIn: parent
                                    text: "sync"
                                    font.pixelSize: 13
                                    color: Theme.accent

                                    NumberAnimation on rotation {
                                        from: 0
                                        to: 360
                                        duration: 900
                                        loops: Animation.Infinite
                                        running: wallCell.applyingThis
                                    }
                                }
                            }

                            MouseArea {
                                id: thumbMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.selectWallpaper(wallCell.modelData.path, wallCell.index)
                                onDoubleClicked: win.selectAndApply(wallCell.modelData.path, wallCell.index)
                            }
                        }
                    }

                    // thin scroll indicator when the grid overflows
                    Rectangle {
                        readonly property real trackHeight: Math.max(1, wallGrid.height - win.scrollInset * 2)

                        visible: wallGrid.contentHeight > wallGrid.height + 1
                        width: 3
                        radius: 1.5
                        color: Qt.alpha(Theme.accent, 0.7)
                        height: Math.min(trackHeight, Math.max(24, trackHeight * wallGrid.height / Math.max(1, wallGrid.contentHeight)))
                        x: parent.width - 5
                        y: win.scrollInset + (trackHeight - height) * Math.max(0, Math.min(1, wallGrid.contentY / Math.max(1, wallGrid.contentHeight - wallGrid.height)))
                    }

                    // empty / loading state
                    Column {
                        anchors.centerIn: parent
                        visible: win.results.length === 0
                        spacing: 6

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: Wallpaper.ready ? "image_not_supported" : "hourglass_top"
                            color: Qt.alpha(Theme.subtext, 0.55)
                            font.family: Theme.material
                            font.pixelSize: 30
                            renderType: Text.QtRendering
                            font.variableAxes: ({
                                    "FILL": 0
                                })
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: Wallpaper.ready ? (win.query.length > 0 ? "No matching wallpapers" : "No wallpapers found") : "Scanning wallpapers…"
                            color: Theme.subtextSoft
                            font.family: Theme.mono
                            font.pixelSize: 12
                            renderType: Text.NativeRendering
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            visible: Wallpaper.ready && win.query.length === 0
                            text: "Add images to ~/Downloads/wallpapers"
                            color: Qt.alpha(Theme.subtext, 0.65)
                            font.family: Theme.mono
                            font.pixelSize: 10
                            renderType: Text.NativeRendering
                        }
                    }
                }
            }

            // ── footer ──────────────────────────────────────────────
            Item {
                width: parent.width
                height: 20

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: Text.AlignHCenter
                    text: "esc close · tab section · hjkl browse · gg/G first/last · i / search · enter apply · w wallpapers · o source colors · s schemes · shift+s sort · c current"
                    color: Qt.alpha(Theme.subtext, 0.55)
                    font.family: Theme.mono
                    font.pixelSize: 9
                    elide: Text.ElideRight
                    renderType: Text.NativeRendering
                }
            }
        }
    }
}
