import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.components
import qs.theme

// Floating keybind overview for umbriel + nshell.
// Uses FloatingWindow (an xdg-toplevel) so umbriel manages it like any app
// window: window rules, floating/tiling toggle, focus and borders.
FloatingWindow {
    id: win

    property bool shown: false
    property string query: ""
    property string activeCategory: "all"

    readonly property var categories: [
        {
            id: "apps",
            title: "Apps & Session",
            icon: "apps",
            tint: Theme.accent,
            shortcuts: [
                {
                    keys: ["Mod", "S"],
                    label: "Toggle dashboard"
                },
                {
                    keys: ["Mod", "Alt", "C"],
                    label: "Toggle floating calendar"
                },
                {
                    keys: ["Mod", "Alt", "V"],
                    label: "Toggle clipboard history"
                },
                {
                    keys: ["Mod", "Alt", "E"],
                    label: "Toggle emoji picker"
                },
                {
                    keys: ["Mod", "Shift", "M"],
                    label: "Toggle Now Playing visualizer"
                },
                {
                    keys: ["Mod", "D"],
                    label: "Open app launcher"
                },
                {
                    keys: ["Mod", "W"],
                    label: "Open wallpaper panel"
                },
                {
                    keys: ["Mod", "N"],
                    label: "Open network panel"
                },
                {
                    keys: ["Mod", "B"],
                    label: "Open bluetooth panel"
                },
                {
                    keys: ["Mod", "P"],
                    label: "Open notifications"
                },
                {
                    keys: ["Mod", "Escape"],
                    label: "Open session menu"
                },
                {
                    keys: ["Mod", "Shift", "Escape"],
                    label: "Toggle shortcuts inhibit"
                },
                {
                    keys: ["Mod", "Shift", "/"],
                    label: "Toggle this cheatsheet"
                },
                {
                    keys: ["Mod", "Return"],
                    label: "Open terminal (kitty)"
                },
                {
                    keys: ["Mod", "E"],
                    label: "Open floating Yazi"
                },
                {
                    keys: ["Alt", "Tab"],
                    label: "Window switcher"
                },
                {
                    keys: ["Print"],
                    label: "Screenshot output"
                },
                {
                    keys: ["Ctrl", "Print"],
                    label: "Screenshot region"
                },
                {
                    keys: ["Mod", "Print"],
                    label: "Screenshot window"
                },
                {
                    keys: ["Mod", "O"],
                    label: "Toggle window opacity"
                },
                {
                    keys: ["Mod", "Shift", "I"],
                    label: "Power off display"
                }
            ]
        },
        {
            id: "media",
            title: "Media Keys",
            icon: "tune",
            tint: Theme.tertiary,
            shortcuts: [
                {
                    keys: ["Vol +"],
                    label: "Raise volume"
                },
                {
                    keys: ["Vol −"],
                    label: "Lower volume"
                },
                {
                    keys: ["Mute"],
                    label: "Mute audio output"
                },
                {
                    keys: ["Mic mute"],
                    label: "Mute microphone"
                },
                {
                    keys: ["Play"],
                    label: "Play / pause media"
                },
                {
                    keys: ["Next"],
                    label: "Next track"
                },
                {
                    keys: ["Prev"],
                    label: "Previous track"
                },
                {
                    keys: ["Bright +"],
                    label: "Brightness up"
                },
                {
                    keys: ["Bright −"],
                    label: "Brightness down"
                }
            ]
        },
        {
            id: "focus",
            title: "Focus & Move",
            icon: "open_with",
            tint: Theme.secondary,
            shortcuts: [
                {
                    keys: ["Mod", "H"],
                    label: "Focus window left"
                },
                {
                    keys: ["Mod", "J"],
                    label: "Focus down / workspace below"
                },
                {
                    keys: ["Mod", "K"],
                    label: "Focus up / workspace above"
                },
                {
                    keys: ["Mod", "L"],
                    label: "Focus window right"
                },
                {
                    keys: ["Mod", "Tab"],
                    label: "Focus next window"
                },
                {
                    keys: ["Mod", "Ctrl", "H"],
                    label: "Move column left"
                },
                {
                    keys: ["Mod", "Ctrl", "L"],
                    label: "Move column right"
                },
                {
                    keys: ["Mod", "Ctrl", "J"],
                    label: "Move down / workspace below"
                },
                {
                    keys: ["Mod", "Ctrl", "K"],
                    label: "Move up / workspace above"
                },
                {
                    keys: ["Mod", "C"],
                    label: "Center column"
                },
                {
                    keys: ["Mod", "Shift", "C"],
                    label: "Center floating window"
                },
                {
                    keys: ["Mod", "Shift", "WheelUp"],
                    label: "Focus window on the left"
                },
                {
                    keys: ["Mod", "Shift", "WheelDown"],
                    label: "Focus window on the right"
                }
            ]
        },
        {
            id: "workspaces",
            title: "Workspaces",
            icon: "grid_view",
            tint: Theme.accent,
            shortcuts: [
                {
                    keys: ["Mod", "1–9"],
                    label: "Switch to workspace 1–9"
                },
                {
                    keys: ["Mod", "Shift", "1–9"],
                    label: "Move window to workspace 1–9"
                },
                {
                    keys: ["Mod", "Shift", "J"],
                    label: "Move workspace down"
                },
                {
                    keys: ["Mod", "Shift", "K"],
                    label: "Move workspace up"
                },
                {
                    keys: ["Mod", "WheelUp"],
                    label: "Previous workspace"
                },
                {
                    keys: ["Mod", "WheelDown"],
                    label: "Next workspace"
                }
            ]
        },
        {
            id: "window",
            title: "Window State",
            icon: "picture_in_picture",
            tint: Theme.tertiary,
            shortcuts: [
                {
                    keys: ["Mod", "V"],
                    label: "Toggle floating / tiled"
                },
                {
                    keys: ["Mod", "Shift", "V"],
                    label: "Focus floating / tiled window"
                },
                {
                    keys: ["Mod", "F"],
                    label: "Toggle maximize"
                },
                {
                    keys: ["Mod", "M"],
                    label: "Maximize to edges"
                },
                {
                    keys: ["Mod", "Ctrl", "F"],
                    label: "Toggle fullscreen"
                },
                {
                    keys: ["Mod", "Shift", "T"],
                    label: "Toggle centered kitty"
                },
                {
                    keys: ["Mod", "G"],
                    label: "Toggle workspace overview"
                },
                {
                    keys: ["Mod", "Q"],
                    label: "Close focused window"
                }
            ]
        },
        {
            id: "layout",
            title: "Layout & Tabs",
            icon: "dashboard_customize",
            tint: Theme.secondary,
            shortcuts: [
                {
                    keys: ["Mod", "R"],
                    label: "Cycle primary extent"
                },
                {
                    keys: ["Mod", "Shift", "R"],
                    label: "Cycle extent backward"
                },
                {
                    keys: ["Mod", "−"],
                    label: "Shrink primary extent"
                },
                {
                    keys: ["Mod", "="],
                    label: "Grow primary extent"
                },
                {
                    keys: ["Mod", "Ctrl", "−"],
                    label: "Shrink secondary extent"
                },
                {
                    keys: ["Mod", "Ctrl", "="],
                    label: "Grow secondary extent"
                },
                {
                    keys: ["Mod", ","],
                    label: "Consume window left"
                },
                {
                    keys: ["Mod", "."],
                    label: "Consume window right"
                },
                {
                    keys: ["Mod", "Ctrl", ","],
                    label: "Consume from column left"
                },
                {
                    keys: ["Mod", "Ctrl", "."],
                    label: "Consume from column right"
                },
                {
                    keys: ["Mod", "Shift", ","],
                    label: "Consume or expel left"
                },
                {
                    keys: ["Mod", "Shift", "."],
                    label: "Consume or expel right"
                },
                {
                    keys: ["Mod", "T"],
                    label: "Toggle tabbed column"
                },
                {
                    keys: ["Mod", "Alt", "H"],
                    label: "Focus previous tab"
                },
                {
                    keys: ["Mod", "Alt", "L"],
                    label: "Focus next tab"
                }
            ]
        },
        {
            id: "scratchpad",
            title: "Scratchpad",
            icon: "layers",
            tint: Theme.accent,
            shortcuts: [
                {
                    keys: ["Mod", "Shift", "Space"],
                    label: "Move window to scratchpad"
                },
                {
                    keys: ["Mod", "Space"],
                    label: "Toggle scratchpad"
                },
                {
                    keys: ["Mod", "Ctrl", "Space"],
                    label: "Restore from scratchpad"
                }
            ]
        }
    ]

    readonly property var navOrder: ["apps", "media", "focus", "workspaces", "window", "layout", "scratchpad"]
    // Balanced card order for the two-column overview.
    readonly property var cardOrder: ["apps", "layout", "focus", "window", "media", "workspaces", "scratchpad"]

    readonly property int totalCount: {
        var total = 0;
        for (var i = 0; i < win.categories.length; ++i)
            total += win.categories[i].shortcuts.length;
        return total;
    }

    readonly property var filteredCategories: {
        var q = win.query.trim().toLowerCase();
        var tokens = q.length > 0 ? q.split(/\s+/) : [];
        var out = [];

        for (var i = 0; i < win.categories.length; ++i) {
            var cat = win.categories[i];
            var kept = [];

            for (var j = 0; j < cat.shortcuts.length; ++j) {
                var sc = cat.shortcuts[j];
                var haystack = (cat.title + " " + sc.label + " " + sc.keys.join(" ") + " " + sc.keys.join("+")).toLowerCase();
                var matches = true;
                for (var k = 0; k < tokens.length; ++k) {
                    if (haystack.indexOf(tokens[k]) < 0) {
                        matches = false;
                        break;
                    }
                }
                if (matches)
                    kept.push(sc);
            }

            out.push({
                id: cat.id,
                title: cat.title,
                icon: cat.icon,
                tint: cat.tint,
                shortcuts: kept,
                count: kept.length
            });
        }
        return out;
    }

    readonly property int filteredCount: {
        var total = 0;
        for (var i = 0; i < win.filteredCategories.length; ++i)
            total += win.filteredCategories[i].count;
        return total;
    }

    readonly property var visibleCategories: {
        var out = [];
        for (var i = 0; i < win.cardOrder.length; ++i) {
            var id = win.cardOrder[i];
            if (win.activeCategory !== "all" && win.activeCategory !== id)
                continue;
            for (var j = 0; j < win.filteredCategories.length; ++j) {
                var cat = win.filteredCategories[j];
                if (cat.id === id && cat.count > 0)
                    out.push(cat);
            }
        }
        return out;
    }

    readonly property var sidebarModel: {
        var out = [
            {
                id: "all",
                title: "Overview",
                icon: "keyboard",
                tint: Theme.accent,
                count: win.filteredCount
            }
        ];

        for (var i = 0; i < win.navOrder.length; ++i) {
            var id = win.navOrder[i];
            for (var j = 0; j < win.categories.length; ++j) {
                var raw = win.categories[j];
                if (raw.id !== id)
                    continue;
                var count = 0;
                for (var k = 0; k < win.filteredCategories.length; ++k) {
                    if (win.filteredCategories[k].id === id) {
                        count = win.filteredCategories[k].count;
                        break;
                    }
                }
                out.push({
                    id: raw.id,
                    title: raw.title,
                    icon: raw.icon,
                    tint: raw.tint,
                    count: count
                });
            }
        }
        return out;
    }

    function pad2(value) {
        var n = Number(value || 0);
        return n < 10 ? "0" + n : String(n);
    }

    function openCheatsheet() {
        win.query = "";
        searchInput.text = "";
        win.activeCategory = "all";
        if (flick)
            flick.contentY = 0;
        win.shown = true;
        focusTimer.restart();
        return true;
    }

    function closeCheatsheet() {
        win.shown = false;
        return true;
    }

    function toggle() {
        if (win.shown)
            win.closeCheatsheet();
        else
            win.openCheatsheet();
        return win.shown;
    }

    title: "Keybind Cheatsheet"
    implicitWidth: 1160
    implicitHeight: 760
    // Tall enough to keep the last sidebar category visible.
    minimumSize: Qt.size(620, 470)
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
                searchInput.forceActiveFocus();
        }
    }

    Rectangle {
        id: surface
        anchors.fill: parent
        color: Theme.floatingBg

        // Warm accent wash across the header.
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: 200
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

        // Rectangle {
        //     anchors.left: parent.left
        //     anchors.right: parent.right
        //     anchors.top: parent.top
        //     height: 1
        //     color: Qt.alpha(Theme.accent, 0.38)
        // }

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
                if (event.key === Qt.Key_Escape) {
                    win.closeCheatsheet();
                    event.accepted = true;
                } else if ((event.key === Qt.Key_Slash) || (event.key === Qt.Key_F && (event.modifiers & Qt.ControlModifier) !== 0)) {
                    searchInput.forceActiveFocus();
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
                        text: "keyboard_command_key"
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
                            text: "KEYBINDS"
                            color: Theme.textSoft
                            font.family: Theme.mono
                            font.pixelSize: 17
                            font.weight: Font.Medium
                            font.letterSpacing: 2.0
                            renderType: Text.NativeRendering
                        }

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: modLabel.implicitWidth + 14
                            height: 18
                            radius: 9
                            color: Qt.alpha(Theme.accent, 0.10)
                            border.width: 1
                            border.color: Qt.alpha(Theme.accent, 0.22)

                            Text {
                                id: modLabel
                                anchors.centerIn: parent
                                text: "MOD = SUPER"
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
                        text: "umbriel · nshell — quick reference"
                        color: Qt.alpha(Theme.subtext, 0.72)
                        font.family: Theme.mono
                        font.pixelSize: 10
                        renderType: Text.NativeRendering
                    }
                }

                // Search field
                Rectangle {
                    id: searchBox
                    anchors.right: closeButton.left
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 270
                    height: 34
                    radius: 9
                    color: searchInput.activeFocus ? Theme.fieldBgFocus : Theme.fieldBg
                    border.width: 1
                    border.color: searchInput.activeFocus ? Qt.alpha(Theme.accent, 0.55) : Qt.alpha(Theme.accent, 0.16)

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
                        id: searchIcon
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: "search"
                        font.pixelSize: 15
                        fill: 0
                        color: searchInput.activeFocus ? Theme.accent : Qt.alpha(Theme.subtext, 0.72)

                        Behavior on color {
                            ColorAnimation {
                                duration: Theme.durHover
                            }
                        }
                    }

                    TextInput {
                        id: searchInput
                        anchors.left: searchIcon.right
                        anchors.leftMargin: 7
                        anchors.right: clearButton.left
                        anchors.rightMargin: 4
                        anchors.verticalCenter: parent.verticalCenter
                        height: parent.height
                        verticalAlignment: TextInput.AlignVCenter
                        color: Theme.textSoft
                        selectionColor: Theme.accent
                        selectedTextColor: Theme.bg
                        font.family: Theme.mono
                        font.pixelSize: 11
                        clip: true
                        selectByMouse: true
                        activeFocusOnTab: false

                        onTextChanged: {
                            if (win.query !== searchInput.text) {
                                win.query = searchInput.text;
                                if (flick)
                                    flick.contentY = 0;
                            }
                        }

                        Keys.onPressed: function (event) {
                            if (event.key === Qt.Key_Escape) {
                                win.closeCheatsheet();
                                event.accepted = true;
                            }
                        }
                    }

                    Text {
                        anchors.left: searchInput.left
                        anchors.right: searchInput.right
                        anchors.verticalCenter: parent.verticalCenter
                        visible: searchInput.text.length === 0
                        text: "Filter keybinds…"
                        color: Qt.alpha(Theme.subtext, 0.48)
                        font.family: Theme.mono
                        font.pixelSize: 10
                        elide: Text.ElideRight
                        renderType: Text.NativeRendering
                    }

                    Item {
                        id: clearButton
                        anchors.right: parent.right
                        anchors.rightMargin: 5
                        anchors.verticalCenter: parent.verticalCenter
                        width: 22
                        height: 22
                        visible: searchInput.text.length > 0

                        IconText {
                            anchors.centerIn: parent
                            text: "close"
                            font.pixelSize: 13
                            fill: 0
                            color: clearMouse.containsMouse ? Theme.urgent : Qt.alpha(Theme.subtext, 0.7)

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
                                searchInput.text = "";
                                searchInput.forceActiveFocus();
                            }
                        }
                    }
                }

                Item {
                    id: closeButton
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 30
                    height: 30

                    Rectangle {
                        anchors.fill: parent
                        radius: 8
                        color: closeMouse.containsMouse ? Qt.alpha(Theme.urgent, 0.14) : Theme.controlBgHover
                        border.width: 1
                        border.color: closeMouse.containsMouse ? Qt.alpha(Theme.urgent, 0.40) : Qt.alpha(Theme.accent, 0.14)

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

                    IconText {
                        anchors.centerIn: parent
                        text: "close"
                        font.pixelSize: 15
                        fill: 0
                        color: closeMouse.containsMouse ? Theme.urgent : Qt.alpha(Theme.subtext, 0.85)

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
                        onClicked: win.closeCheatsheet()
                    }
                }
            }

            Rectangle {
                id: topDivider
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: header.bottom
                anchors.topMargin: 10
                height: 1
                color: Qt.alpha(Theme.accent, 0.14)
            }

            // ── Sidebar ─────────────────────────────────────────────
            Rectangle {
                id: sidebar
                anchors.left: parent.left
                anchors.top: topDivider.bottom
                anchors.bottom: footer.top
                anchors.leftMargin: 16
                anchors.topMargin: 12
                anchors.bottomMargin: 10
                width: 194
                radius: 12
                color: Theme.controlBg
                border.width: 1
                border.color: Qt.alpha(Theme.accent, 0.12)
                clip: true

                Column {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 3

                    Item {
                        width: parent.width
                        height: 24

                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            text: "SECTIONS"
                            color: Qt.alpha(Theme.subtext, 0.52)
                            font.family: Theme.mono
                            font.pixelSize: 8
                            font.weight: Font.Medium
                            font.letterSpacing: 1.4
                            renderType: Text.NativeRendering
                        }
                    }

                    Repeater {
                        model: win.sidebarModel

                        delegate: Rectangle {
                            required property var modelData

                            readonly property bool active: win.activeCategory === modelData.id
                            readonly property bool hovered: navMouse.containsMouse

                            width: parent.width
                            height: 34
                            radius: 8
                            color: active ? Qt.alpha(Theme.accent, 0.15) : (hovered ? Theme.controlBgHover : "transparent")
                            border.width: active ? 1 : 0
                            border.color: Qt.alpha(Theme.accent, 0.36)

                            Behavior on color {
                                ColorAnimation {
                                    duration: Theme.durHover
                                }
                            }

                            Rectangle {
                                visible: parent.active
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                width: 2
                                height: 16
                                radius: 1
                                color: Theme.accent
                            }

                            IconText {
                                id: navIcon
                                anchors.left: parent.left
                                anchors.leftMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.icon
                                font.pixelSize: 15
                                fill: 0
                                color: parent.active ? Theme.accent : (parent.hovered ? Theme.textSoft : Qt.alpha(Theme.subtext, 0.78))

                                Behavior on color {
                                    ColorAnimation {
                                        duration: Theme.durHover
                                    }
                                }
                            }

                            Text {
                                id: navLabel
                                anchors.left: navIcon.right
                                anchors.leftMargin: 8
                                anchors.right: navCount.left
                                anchors.rightMargin: 6
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.title
                                color: parent.active ? Theme.accent : (parent.hovered ? Theme.textSoft : Qt.alpha(Theme.subtext, 0.88))
                                font.family: Theme.mono
                                font.pixelSize: 10
                                font.weight: parent.active ? Font.DemiBold : Font.Normal
                                elide: Text.ElideRight
                                renderType: Text.NativeRendering

                                Behavior on color {
                                    ColorAnimation {
                                        duration: Theme.durHover
                                    }
                                }
                            }

                            Text {
                                id: navCount
                                anchors.right: parent.right
                                anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                text: String(modelData.count)
                                color: parent.active ? Qt.alpha(Theme.accent, 0.9) : Qt.alpha(Theme.subtext, 0.5)
                                font.family: Theme.mono
                                font.pixelSize: 9
                                renderType: Text.NativeRendering
                            }

                            MouseArea {
                                id: navMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    win.activeCategory = modelData.id;
                                    if (flick)
                                        flick.contentY = 0;
                                }
                            }
                        }
                    }
                }
            }

            // ── Shortcut cards ──────────────────────────────────────
            Item {
                id: contentArea
                anchors.left: sidebar.right
                anchors.leftMargin: 14
                anchors.right: parent.right
                anchors.rightMargin: 16
                anchors.top: sidebar.top
                anchors.bottom: sidebar.bottom

                Flickable {
                    id: flick
                    anchors.fill: parent
                    clip: true
                    contentWidth: width
                    contentHeight: grid.implicitHeight + 2
                    boundsBehavior: Flickable.StopAtBounds
                    flickableDirection: Flickable.VerticalFlick
                    interactive: contentHeight > height

                    GridLayout {
                        id: grid
                        width: flick.width - 10
                        columns: win.visibleCategories.length > 1 && flick.width >= 660 ? 2 : 1
                        columnSpacing: 12
                        rowSpacing: 12

                        Repeater {
                            model: win.visibleCategories

                            delegate: Rectangle {
                                id: card
                                required property var modelData

                                readonly property var cat: modelData

                                implicitHeight: cardColumn.implicitHeight + 28
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.preferredWidth: 360
                                radius: 12
                                color: Theme.controlBg
                                border.width: 1
                                border.color: Qt.alpha(Theme.accent, 0.14)

                                // Subtle accent notch along the top edge.
                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.leftMargin: 14
                                    anchors.rightMargin: 14
                                    // anchors.topMargin: -1
                                    height: 4
                                    radius: 2
                                    color: Qt.alpha(cat.tint, 0.32)
                                }

                                Column {
                                    id: cardColumn
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.margins: 14
                                    spacing: 8

                                    Item {
                                        width: parent.width
                                        height: 24

                                        Rectangle {
                                            id: catIconTile
                                            anchors.left: parent.left
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 24
                                            height: 24
                                            radius: 7
                                            color: Qt.alpha(cat.tint, 0.13)
                                            border.width: 1
                                            border.color: Qt.alpha(cat.tint, 0.30)

                                            IconText {
                                                anchors.centerIn: parent
                                                text: cat.icon
                                                font.pixelSize: 14
                                                color: cat.tint
                                                fill: 0
                                            }
                                        }

                                        Text {
                                            anchors.left: catIconTile.right
                                            anchors.leftMargin: 8
                                            anchors.right: catCount.left
                                            anchors.rightMargin: 8
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: cat.title.toUpperCase()
                                            color: Theme.textSoft
                                            font.family: Theme.mono
                                            font.pixelSize: 10
                                            font.weight: Font.DemiBold
                                            font.letterSpacing: 1.1
                                            elide: Text.ElideRight
                                            renderType: Text.NativeRendering
                                        }

                                        Text {
                                            id: catCount
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: win.pad2(cat.count)
                                            color: Qt.alpha(cat.tint, 0.72)
                                            font.family: Theme.mono
                                            font.pixelSize: 9
                                            font.weight: Font.Medium
                                            renderType: Text.NativeRendering
                                        }
                                    }

                                    Rectangle {
                                        width: parent.width
                                        height: 1
                                        color: Qt.alpha(Theme.accent, 0.10)
                                    }

                                    Column {
                                        id: rowsCol
                                        width: parent.width
                                        spacing: 1

                                        Repeater {
                                            model: cat.shortcuts

                                            delegate: Item {
                                                id: shortcutRow
                                                required property var modelData

                                                readonly property bool rowHovered: rowHoverArea.containsMouse

                                                width: rowsCol.width
                                                height: Math.max(26, rowLabel.implicitHeight + 6)

                                                Rectangle {
                                                    anchors.fill: parent
                                                    anchors.leftMargin: -6
                                                    anchors.rightMargin: -6
                                                    radius: 6
                                                    color: shortcutRow.rowHovered ? Qt.alpha(Theme.accent, 0.075) : "transparent"

                                                    Behavior on color {
                                                        ColorAnimation {
                                                            duration: 90
                                                        }
                                                    }
                                                }

                                                Item {
                                                    id: keysBox
                                                    anchors.left: parent.left
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    width: 142
                                                    height: 20

                                                    Row {
                                                        id: keyRow
                                                        anchors.right: parent.right
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        spacing: 2

                                                        Repeater {
                                                            model: shortcutRow.modelData.keys

                                                            delegate: Row {
                                                                id: keyGroup
                                                                required property var modelData
                                                                required property int index

                                                                height: 20
                                                                spacing: 2

                                                                Text {
                                                                    visible: keyGroup.index > 0
                                                                    width: visible ? implicitWidth : 0
                                                                    height: 20
                                                                    verticalAlignment: Text.AlignVCenter
                                                                    text: "+"
                                                                    color: Qt.alpha(Theme.subtext, 0.42)
                                                                    font.family: Theme.mono
                                                                    font.pixelSize: 9
                                                                    renderType: Text.NativeRendering
                                                                }

                                                                Rectangle {
                                                                    id: keyCap
                                                                    readonly property bool modifier: ["mod", "ctrl", "shift", "alt", "super"].indexOf(String(keyGroup.modelData).toLowerCase()) >= 0

                                                                    width: capLabel.implicitWidth + 10
                                                                    height: 20
                                                                    radius: 4
                                                                    color: modifier ? Qt.alpha(Theme.accent, shortcutRow.rowHovered ? 0.24 : 0.14) : Qt.alpha(Theme.surfaceHigh, shortcutRow.rowHovered ? 0.42 : 0.30)
                                                                    border.width: 1
                                                                    border.color: modifier ? Qt.alpha(Theme.accent, 0.38) : Qt.alpha(Theme.accent, 0.13)

                                                                    Behavior on color {
                                                                        ColorAnimation {
                                                                            duration: 90
                                                                        }
                                                                    }

                                                                    Text {
                                                                        id: capLabel
                                                                        anchors.centerIn: parent
                                                                        text: String(keyGroup.modelData)
                                                                        color: keyCap.modifier ? Theme.accent : Theme.textSoft
                                                                        font.family: Theme.mono
                                                                        font.pixelSize: 9
                                                                        font.weight: Font.Medium
                                                                        renderType: Text.NativeRendering
                                                                    }
                                                                }
                                                            }
                                                        }
                                                    }
                                                }

                                                Text {
                                                    id: rowLabel
                                                    anchors.left: keysBox.right
                                                    anchors.leftMargin: 10
                                                    anchors.right: parent.right
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    text: shortcutRow.modelData.label
                                                    color: shortcutRow.rowHovered ? Theme.textSoft : Qt.alpha(Theme.subtext, 0.94)
                                                    font.family: Theme.mono
                                                    font.pixelSize: 10
                                                    wrapMode: Text.Wrap
                                                    maximumLineCount: 2
                                                    elide: Text.ElideRight
                                                    lineHeight: 1.05
                                                    renderType: Text.NativeRendering

                                                    Behavior on color {
                                                        ColorAnimation {
                                                            duration: 90
                                                        }
                                                    }
                                                }

                                                MouseArea {
                                                    id: rowHoverArea
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    acceptedButtons: Qt.NoButton
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Thin scroll indicator, matching the shell panels.
                Rectangle {
                    visible: flick.contentHeight > flick.height + 1
                    width: 3
                    radius: 1.5
                    color: Qt.alpha(Theme.accent, 0.55)
                    height: Math.min(flick.height, Math.max(28, flick.height * flick.height / Math.max(1, flick.contentHeight)))
                    x: contentArea.width - 3
                    y: (flick.height - height) * Math.max(0, Math.min(1, flick.contentY / Math.max(1, flick.contentHeight - flick.height)))
                }

                // Empty state
                Item {
                    anchors.fill: parent
                    visible: win.filteredCount === 0

                    Column {
                        anchors.centerIn: parent
                        width: Math.min(360, parent.width - 40)
                        spacing: 10

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 64
                            height: 64
                            radius: 18
                            color: Qt.alpha(Theme.accent, 0.08)
                            border.width: 1
                            border.color: Qt.alpha(Theme.accent, 0.18)

                            IconText {
                                anchors.centerIn: parent
                                text: "search_off"
                                font.pixelSize: 28
                                color: Qt.alpha(Theme.accent, 0.65)
                                fill: 0
                            }
                        }

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: "No shortcuts found"
                            color: Theme.textSoft
                            font.family: Theme.mono
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            renderType: Text.NativeRendering
                        }

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: "Try another keyword or pick a different section."
                            color: Qt.alpha(Theme.subtext, 0.72)
                            font.family: Theme.mono
                            font.pixelSize: 10
                            wrapMode: Text.WordWrap
                            renderType: Text.NativeRendering
                        }
                    }
                }
            }

            // ── Footer ──────────────────────────────────────────────
            Item {
                id: footer
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.leftMargin: 20
                anchors.rightMargin: 16
                anchors.bottomMargin: 8
                height: 24

                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 1
                    color: Qt.alpha(Theme.accent, 0.10)
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.topMargin: 4
                    spacing: 12

                    Text {
                        Layout.fillWidth: true
                        text: (win.query.length > 0 || win.activeCategory !== "all") ? win.filteredCount + " of " + win.totalCount + " shortcuts shown" : win.totalCount + " shortcuts"
                        color: Qt.alpha(Theme.subtext, 0.58)
                        font.family: Theme.mono
                        font.pixelSize: 9
                        elide: Text.ElideRight
                        renderType: Text.NativeRendering
                    }

                    Text {
                        text: "type to filter · esc close · Mod+V float / tile"
                        color: Qt.alpha(Theme.subtext, 0.50)
                        font.family: Theme.mono
                        font.pixelSize: 9
                        renderType: Text.NativeRendering
                    }
                }
            }
        }
    }
}
