import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pipewire
import qs.services
import qs.components
import qs.theme

PanelWindow {
    id: win

    property var barWindow: null
    property real anchorX: 0
    property bool open: false
    property bool centered: false

    property real micLevel: 0
    property string focusSection: "output"
    property string focusControl: "slider"
    property int selectedOutput: 0
    property int selectedInput: 0
    property int selectedApp: 0

    readonly property var sectionOrder: {
        var out = ["output"];
        if (win.appGroups.length > 0)
            out.push("apps");
        if (Audio.source !== null)
            out.push("input");
        return out;
    }

    readonly property real barOffsetX: win.barWindow ? (win.width - win.barWindow.width) / 2 : 0
    readonly property real barOffsetY: win.barWindow ? win.barWindow.margins.top : 12
    readonly property real barBottom: win.barOffsetY + (win.barWindow ? win.barWindow.height : 36)
    readonly property int panelWidth: 340
    readonly property real micNoiseFloorDb: -55

    readonly property var appGroups: {
        var out = [];
        var index = ({});
        var list = Audio.streams || [];
        for (var i = 0; i < list.length; i++) {
            var s = list[i];
            if (!s || !s.audio)
                continue;
            var n = Audio.streamName(s) || "?";
            if (index[n] === undefined) {
                index[n] = out.length;
                out.push({
                    name: n,
                    nodes: [s]
                });
            } else {
                out[index[n]].nodes.push(s);
            }
        }
        return out;
    }

    property real reveal: win.open ? 1 : 0

    function toggle(owner) {
        if (win.open) {
            win.close();
            return;
        }

        if (owner) {
            var p = owner.mapToItem(null, owner.width / 2, 0);
            win.anchorX = p.x;
        }

        win.micLevel = 0;
        win.open = true;
    }

    function close() {
        if (win.open)
            win.open = false;
    }

    function controlsFor(section) {
        if (section === "output") {
            var out = ["slider", "mute"];
            if (Audio.outputChoices.length > 0)
                out.push("devices");
            return out;
        }
        if (section === "input") {
            var inp = ["slider", "mute"];
            if (Audio.inputs.length > 0)
                inp.push("devices");
            return inp;
        }
        return ["apps"];
    }

    function syncSelections() {
        var outputs = Audio.outputChoices || [];
        win.selectedOutput = 0;
        for (var i = 0; i < outputs.length; i++) {
            if (outputs[i].active) {
                win.selectedOutput = i;
                break;
            }
        }
        var inputs = Audio.inputs || [];
        win.selectedInput = 0;
        for (var j = 0; j < inputs.length; j++) {
            if (Audio.source && inputs[j].name === Audio.source.name) {
                win.selectedInput = j;
                break;
            }
        }
        if (win.selectedApp < 0 || win.selectedApp >= win.appGroups.length)
            win.selectedApp = 0;
    }

    function cycleSection(delta) {
        var sections = win.sectionOrder;
        if (sections.length === 0)
            return;
        var cur = sections.indexOf(win.focusSection);
        if (cur < 0)
            cur = 0;
        var next = (cur + delta + sections.length) % sections.length;
        win.focusSection = sections[next];
        win.focusControl = win.focusSection === "apps" ? "apps" : "slider";
        win.syncSelections();
    }

    function moveVertical(delta) {
        if (win.focusSection === "apps") {
            var n = win.appGroups.length;
            if (n === 0)
                return;
            win.selectedApp = (Math.max(0, Math.min(n - 1, win.selectedApp)) + delta + n) % n;
            return;
        }
        var controls = win.controlsFor(win.focusSection);
        var cur = controls.indexOf(win.focusControl);
        if (cur < 0)
            cur = 0;
        win.focusControl = controls[(cur + delta + controls.length) % controls.length];
    }

    function appNodes(index) {
        var group = win.appGroups[index];
        return group ? (group.nodes || []) : [];
    }

    function appMuted(index) {
        var nodes = win.appNodes(index);
        if (nodes.length === 0)
            return false;
        for (var i = 0; i < nodes.length; i++) {
            if (!nodes[i].audio || !nodes[i].audio.muted)
                return false;
        }
        return true;
    }

    function appVolume(index) {
        var nodes = win.appNodes(index);
        var top = 0;
        for (var i = 0; i < nodes.length; i++) {
            var a = nodes[i].audio;
            if (a && a.volume > top)
                top = a.volume;
        }
        return Math.round(top * 100);
    }

    function setAppVolume(index, pct) {
        var nodes = win.appNodes(index);
        var v = Math.max(0, Math.min(100, pct)) / 100;
        for (var i = 0; i < nodes.length; i++) {
            if (nodes[i].audio)
                nodes[i].audio.volume = v;
        }
    }

    function toggleAppMuted(index) {
        var nodes = win.appNodes(index);
        var next = !win.appMuted(index);
        for (var i = 0; i < nodes.length; i++) {
            if (nodes[i].audio)
                nodes[i].audio.muted = next;
        }
    }

    function moveHorizontal(delta) {
        if (win.focusSection === "apps") {
            if (win.appGroups.length > 0)
                win.setAppVolume(win.selectedApp, win.appVolume(win.selectedApp) + delta * 5);
            return;
        }
        if (win.focusControl === "slider") {
            if (win.focusSection === "output")
                Audio.changeVolume(delta * 5);
            else
                Audio.changeMicVolume(delta * 5);
            return;
        }
        if (win.focusControl === "devices") {
            if (win.focusSection === "output") {
                var n = Audio.outputChoices.length;
                if (n > 0)
                    win.selectedOutput = (Math.max(0, Math.min(n - 1, win.selectedOutput)) + delta + n) % n;
            } else {
                var m = Audio.inputs.length;
                if (m > 0)
                    win.selectedInput = (Math.max(0, Math.min(m - 1, win.selectedInput)) + delta + m) % m;
            }
        }
    }

    function activateFocused() {
        if (win.focusSection === "apps") {
            if (win.appGroups.length > 0)
                win.toggleAppMuted(win.selectedApp);
            return;
        }
        if (win.focusControl === "mute") {
            if (win.focusSection === "output")
                Audio.toggleMute();
            else
                Audio.toggleMicMute();
            return;
        }
        if (win.focusControl === "devices") {
            if (win.focusSection === "output") {
                if (Audio.outputChoices.length > 0)
                    Audio.setOutputChoice(Audio.outputChoices[Math.max(0, Math.min(win.selectedOutput, Audio.outputChoices.length - 1))]);
            } else {
                if (Audio.inputs.length > 0)
                    Audio.setInput(Audio.inputs[Math.max(0, Math.min(win.selectedInput, Audio.inputs.length - 1))]);
            }
        }
    }

    function handleKey(event) {
        var key = event.key;
        var mods = event.modifiers;
        var shift = (mods & Qt.ShiftModifier) !== 0;

        if (key === Qt.Key_Escape) {
            win.close();
            return true;
        }
        if (key === Qt.Key_Tab || key === Qt.Key_Backtab) {
            win.cycleSection((key === Qt.Key_Backtab || shift) ? -1 : 1);
            return true;
        }
        if (key === Qt.Key_J || key === Qt.Key_Down) {
            win.moveVertical(1);
            return true;
        }
        if (key === Qt.Key_K || key === Qt.Key_Up) {
            win.moveVertical(-1);
            return true;
        }
        if (key === Qt.Key_H || key === Qt.Key_Left) {
            win.moveHorizontal(-1);
            return true;
        }
        if (key === Qt.Key_L || key === Qt.Key_Right) {
            win.moveHorizontal(1);
            return true;
        }
        if (key === Qt.Key_Return || key === Qt.Key_Enter) {
            win.activateFocused();
            return true;
        }
        return false;
    }

    function peakToMeter(peak) {
        if (!isFinite(peak) || peak <= 0)
            return 0;
        var amplitude = peak * peak * peak;
        var db = 20 * Math.log(amplitude) / Math.LN10;
        if (db <= win.micNoiseFloorDb)
            return 0;
        return Math.max(0, Math.min(1, (db - win.micNoiseFloorDb) / -win.micNoiseFloorDb));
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
    WlrLayershell.namespace: "nshell-audio-panel"

    Behavior on reveal {
        NumberAnimation {
            duration: win.open ? Theme.durPanelOpen : Theme.durPanelClose
            easing.type: Theme.easeOut
        }
    }

    onOpenChanged: {
        Audio.panelOpen = win.open;
        if (win.open) {
            win.focusSection = "output";
            win.focusControl = "slider";
            win.syncSelections();
            card.forceActiveFocus();
        }
    }

    Connections {
        target: Audio
        function onOutputChoicesChanged() {
            win.syncSelections();
        }
    }

    PwNodePeakMonitor {
        id: micPeak
        node: Audio.source
        enabled: win.open && win.visible
    }

    Timer {
        interval: 45
        repeat: true
        running: win.open && win.visible && Audio.source !== null

        onTriggered: {
            var sample = Audio.micMuted ? 0 : win.peakToMeter(micPeak.peak);
            win.micLevel = sample >= win.micLevel ? sample : Math.max(sample, win.micLevel * 0.78);
        }

        onRunningChanged: if (!running)
            win.micLevel = 0
    }

    MouseArea {
        anchors.fill: parent
        onClicked: win.close()
    }

    Rectangle {
        id: card

        width: win.panelWidth
        height: win.centered ? Math.min(win.height - 48, col.implicitHeight + 24) : Math.min(win.height - win.barBottom - 24, col.implicitHeight + 24)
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
        focus: win.open
        clip: true

        x: win.centered ? Math.round((win.width - width) / 2) : Math.round(Math.max(6, Math.min(win.width - width - 6, win.barOffsetX + win.anchorX - width / 2)))
        y: win.centered ? Math.round((win.height - height) / 2) : Math.round(win.barBottom + 8 + 4 * (1 - win.reveal))

        Keys.onPressed: function (event) {
            if (win.handleKey(event))
                event.accepted = true;
        }

        MouseArea {
            anchors.fill: parent
            onClicked: {}
        }

        Column {
            id: col
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 12
            spacing: 8

            // ── header ──────────────────────────────────────────────
            Item {
                width: parent.width
                height: 24

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Audio"
                    color: Theme.text
                    font.family: Theme.mono
                    font.pixelSize: 14
                    font.letterSpacing: 2
                    font.weight: Font.Medium
                    renderType: Text.NativeRendering
                }

                Item {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 22
                    height: 22

                    IconText {
                        anchors.horizontalCenter: parent.horizontalCenter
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

            // ── output ──────────────────────────────────────────────
            Text {
                text: "OUTPUT"
                color: Theme.subtext
                font.family: Theme.mono
                font.pixelSize: 10
                font.letterSpacing: 1
                renderType: Text.NativeRendering
            }

            Item {
                id: volSlider

                width: parent.width
                height: 30

                readonly property real shownPct: Audio.muted ? 0 : Math.max(0, Math.min(100, Audio.volume))

                function applyAt(mx) {
                    var pct = Math.max(0, Math.min(100, Math.round(mx / volSlider.width * 100)));
                    if (Audio.muted && pct > 0)
                        Audio.toggleMute();
                    Audio.setVolume(pct);
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    text: Audio.muted ? "Muted" : Audio.volume + "%"
                    color: Audio.muted ? Qt.rgba(Theme.subtext.r, Theme.subtext.g, Theme.subtext.b, 0.65) : Theme.accent
                    font.family: Theme.mono
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    renderType: Text.NativeRendering

                    Behavior on color {
                        ColorAnimation {
                            duration: 160
                        }
                    }
                }

                Rectangle {
                    id: volTrack

                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 8
                    radius: 4
                    color: Qt.alpha(Theme.accent, .14)
                    border.width: 1
                    border.color: win.focusSection === "output" && win.focusControl === "slider" ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.65) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)

                    Rectangle {
                        width: parent.width * volSlider.shownPct / 100
                        height: parent.height
                        radius: parent.radius
                        color: Audio.muted ? Theme.muted : Theme.accent

                        Behavior on width {
                            NumberAnimation {
                                duration: 90
                            }
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onPressed: function (m) {
                        volSlider.applyAt(m.x);
                    }
                    onPositionChanged: function (m) {
                        if (pressed)
                            volSlider.applyAt(m.x);
                    }
                    onWheel: function (w) {
                        Audio.changeVolume(w.angleDelta.y > 0 ? 5 : -5);
                    }
                }
            }

            Rectangle {
                id: muteButton
                readonly property bool focused: win.focusSection === "output" && win.focusControl === "mute"
                width: parent.width
                height: 28
                radius: 6
                color: Audio.muted ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14) : ((muteArea.containsMouse || muteButton.focused) ? Qt.alpha(Theme.surfaceHigh, .5) : Qt.alpha(Theme.surface, .5))
                border.width: 1
                border.color: muteButton.focused ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.8) : ((muteArea.containsMouse || Audio.muted) ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.45) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14))

                Behavior on color {
                    ColorAnimation {
                        duration: Theme.durHover
                    }
                }

                Text {
                    anchors.centerIn: parent
                    text: Audio.muted ? "Unmute output" : "Mute output"
                    color: (muteArea.containsMouse || Audio.muted || muteButton.focused) ? Theme.accent : Theme.subtext
                    font.family: Theme.mono
                    font.pixelSize: 12
                    renderType: Text.NativeRendering
                }

                MouseArea {
                    id: muteArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Audio.toggleMute()
                }
            }

            // ── output devices ──────────────────────────────────────
            Text {
                visible: Audio.outputChoices.length > 0
                text: "OUTPUT DEVICE"
                color: Theme.subtext
                font.family: Theme.mono
                font.pixelSize: 10
                font.letterSpacing: 1
                renderType: Text.NativeRendering
            }

            Flickable {
                id: outputFlick

                width: parent.width
                height: visible ? Math.min(outputCol.implicitHeight, 84) : 0
                visible: Audio.outputChoices.length > 0
                contentWidth: width
                contentHeight: outputCol.implicitHeight
                clip: true
                interactive: outputCol.implicitHeight > 84
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.VerticalFlick

                Column {
                    id: outputCol
                    width: outputFlick.width
                    spacing: 4

                    Repeater {
                        model: Audio.outputChoices

                        delegate: Rectangle {
                            id: devTile
                            required property var modelData
                            required property int index

                            readonly property bool isDef: devTile.modelData.active === true
                            readonly property bool focused: win.focusSection === "output" && win.focusControl === "devices" && win.selectedOutput === devTile.index
                            readonly property bool hovered: devArea.containsMouse || devTile.focused

                            width: outputCol.width
                            height: 26
                            radius: 6
                            color: devTile.isDef ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14) : (devTile.hovered ? Theme.surfaceHigh : Theme.surface)
                            border.width: 1
                            border.color: devTile.focused ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.8) : ((devTile.isDef || devTile.hovered) ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.45) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14))

                            Behavior on color {
                                ColorAnimation {
                                    duration: Theme.durHover
                                }
                            }

                            Row {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                spacing: 6

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: devTile.isDef ? "●" : "○"
                                    color: devTile.isDef ? Theme.accent : Theme.subtext
                                    font.family: Theme.mono
                                    font.pixelSize: 11
                                    renderType: Text.NativeRendering
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 22
                                    text: devTile.modelData.label || Audio.label(devTile.modelData)
                                    color: (devTile.isDef || devTile.hovered) ? Theme.accent : Theme.text
                                    font.family: Theme.mono
                                    font.pixelSize: 12
                                    elide: Text.ElideRight
                                    renderType: Text.NativeRendering
                                }
                            }

                            MouseArea {
                                id: devArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Audio.setOutputChoice(devTile.modelData)
                            }
                        }
                    }
                }
            }

            // ── per-app mixer ───────────────────────────────────────
            Rectangle {
                width: parent.width
                height: 1
                visible: win.appGroups.length > 0
                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
            }

            Text {
                visible: win.appGroups.length > 0
                text: "APPS"
                color: Theme.subtext
                font.family: Theme.mono
                font.pixelSize: 10
                font.letterSpacing: 1
                renderType: Text.NativeRendering
            }

            Flickable {
                id: appsFlick

                width: parent.width
                height: visible ? Math.min(appsCol.implicitHeight, 156) : 0
                visible: win.appGroups.length > 0
                contentWidth: width
                contentHeight: appsCol.implicitHeight
                clip: true
                interactive: appsCol.implicitHeight > 156
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.VerticalFlick

                Column {
                    id: appsCol
                    width: appsFlick.width
                    spacing: 8

                    Repeater {
                        model: win.appGroups

                        delegate: Item {
                            id: appRow
                            required property var modelData
                            required property int index

                            readonly property bool focused: win.focusSection === "apps" && win.selectedApp === appRow.index
                            readonly property var nodes: modelData.nodes || []
                            readonly property bool appMuted: {
                                if (appRow.nodes.length === 0)
                                    return false;
                                for (var i = 0; i < appRow.nodes.length; i++) {
                                    if (!appRow.nodes[i].audio || !appRow.nodes[i].audio.muted)
                                        return false;
                                }
                                return true;
                            }
                            readonly property int nodeVol: {
                                var top = 0;
                                for (var i = 0; i < appRow.nodes.length; i++) {
                                    var a = appRow.nodes[i].audio;
                                    if (a && a.volume > top)
                                        top = a.volume;
                                }
                                return Math.round(top * 100);
                            }

                            function applyVol(pct) {
                                var v = Math.max(0, Math.min(100, pct)) / 100;
                                for (var i = 0; i < appRow.nodes.length; i++) {
                                    if (appRow.nodes[i].audio)
                                        appRow.nodes[i].audio.volume = v;
                                }
                            }

                            function toggleMuted() {
                                var next = !appRow.appMuted;
                                for (var i = 0; i < appRow.nodes.length; i++) {
                                    if (appRow.nodes[i].audio)
                                        appRow.nodes[i].audio.muted = next;
                                }
                            }

                            width: appsCol.width
                            height: 32

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: -2
                                radius: 6
                                visible: appRow.focused
                                color: Qt.alpha(Theme.accent, 0.10)
                                border.width: 1
                                border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.55)
                            }

                            Item {
                                id: appMute

                                anchors.left: parent.left
                                anchors.top: parent.top
                                width: 18
                                height: 18

                                IconText {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: appRow.appMuted ? "volume_off" : "volume_up"
                                    font.pixelSize: 15
                                    color: appRow.appMuted ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.4) : Theme.accent
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: appRow.toggleMuted()
                                }
                            }

                            Text {
                                anchors.left: appMute.right
                                anchors.leftMargin: 6
                                anchors.verticalCenter: appMute.verticalCenter
                                anchors.verticalCenterOffset: 1
                                anchors.right: appPct.left
                                anchors.rightMargin: 6
                                text: appRow.nodes.length > 1 ? appRow.modelData.name + "  ×" + appRow.nodes.length : appRow.modelData.name
                                color: appRow.appMuted ? Theme.subtext : Theme.text
                                font.family: Theme.mono
                                font.pixelSize: 12
                                elide: Text.ElideRight
                                renderType: Text.NativeRendering
                            }

                            Text {
                                id: appPct

                                anchors.right: parent.right
                                anchors.verticalCenter: appMute.verticalCenter
                                anchors.verticalCenterOffset: 1
                                text: appRow.nodeVol + "%"
                                color: appRow.appMuted ? Theme.subtext : Theme.accent
                                font.family: Theme.mono
                                font.pixelSize: 12
                                font.weight: Font.Medium
                                renderType: Text.NativeRendering

                                Behavior on color {
                                    ColorAnimation {
                                        duration: 160
                                    }
                                }
                            }

                            Rectangle {
                                id: appTrack

                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: 8
                                radius: 4
                                color: Theme.surfaceHigh

                                Rectangle {
                                    width: parent.width * appRow.nodeVol / 100
                                    height: parent.height
                                    radius: parent.radius
                                    color: appRow.appMuted ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.4) : Theme.accent
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    anchors.topMargin: -8
                                    anchors.bottomMargin: -4
                                    cursorShape: Qt.PointingHandCursor
                                    onPressed: function (m) {
                                        appRow.applyVol(Math.round(m.x / appTrack.width * 100));
                                    }
                                    onPositionChanged: function (m) {
                                        if (pressed)
                                            appRow.applyVol(Math.round(m.x / appTrack.width * 100));
                                    }
                                    onWheel: function (w) {
                                        appRow.applyVol(appRow.nodeVol + (w.angleDelta.y > 0 ? 5 : -5));
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ── input ───────────────────────────────────────────────
            Rectangle {
                width: parent.width
                height: 1
                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
            }

            Text {
                text: "INPUT"
                color: Theme.subtext
                font.family: Theme.mono
                font.pixelSize: 10
                font.letterSpacing: 1
                renderType: Text.NativeRendering
            }

            Flickable {
                id: inputFlick

                width: parent.width
                height: visible ? Math.min(inputCol.implicitHeight, 84) : 0
                visible: Audio.inputs.length > 0
                contentWidth: width
                contentHeight: inputCol.implicitHeight
                clip: true
                interactive: inputCol.implicitHeight > 84
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.VerticalFlick

                Column {
                    id: inputCol
                    width: inputFlick.width
                    spacing: 4

                    Repeater {
                        model: Audio.inputs

                        delegate: Rectangle {
                            id: inTile
                            required property var modelData
                            required property int index

                            readonly property bool isDef: Audio.source !== null && inTile.modelData.name === Audio.source.name
                            readonly property bool focused: win.focusSection === "input" && win.focusControl === "devices" && win.selectedInput === inTile.index
                            readonly property bool hovered: inArea.containsMouse || inTile.focused

                            width: inputCol.width
                            height: 26
                            radius: 6
                            color: inTile.isDef ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14) : (inTile.hovered ? Theme.surfaceHigh : Theme.surface)
                            border.width: 1
                            border.color: inTile.focused ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.8) : ((inTile.isDef || inTile.hovered) ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.45) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14))

                            Behavior on color {
                                ColorAnimation {
                                    duration: Theme.durHover
                                }
                            }

                            Row {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                spacing: 6

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: inTile.isDef ? "●" : "○"
                                    color: inTile.isDef ? Theme.accent : Theme.subtext
                                    font.family: Theme.mono
                                    font.pixelSize: 11
                                    renderType: Text.NativeRendering
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 22
                                    text: Audio.label(inTile.modelData)
                                    color: (inTile.isDef || inTile.hovered) ? Theme.accent : Theme.text
                                    font.family: Theme.mono
                                    font.pixelSize: 12
                                    elide: Text.ElideRight
                                    renderType: Text.NativeRendering
                                }
                            }

                            MouseArea {
                                id: inArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Audio.setInput(inTile.modelData)
                            }
                        }
                    }
                }
            }

            Item {
                width: parent.width
                height: 16
                visible: Audio.source !== null

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Microphone"
                    color: Theme.subtext
                    font.family: Theme.mono
                    font.pixelSize: 11
                    renderType: Text.NativeRendering
                }

                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: Audio.micMuted ? "Muted" : "Active"
                    color: Audio.micMuted ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.55) : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.7)
                    font.family: Theme.mono
                    font.pixelSize: 11
                    renderType: Text.NativeRendering
                }
            }

            Item {
                width: parent.width
                height: visible ? 8 : 0
                visible: Audio.source !== null

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 8
                    radius: 4
                    color: Qt.alpha(Theme.accent, .14)
                    border.width: 1
                    border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)

                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: parent.width * win.micLevel
                        radius: parent.radius
                        color: Audio.micMuted ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25) : Theme.accent
                    }
                }
            }

            Item {
                id: micSlider

                width: parent.width
                height: 30
                visible: Audio.source !== null

                readonly property real shownPct: Audio.micMuted ? 0 : Math.max(0, Math.min(100, Audio.micVolume))

                function applyAt(mx) {
                    var pct = Math.max(0, Math.min(100, Math.round(mx / micSlider.width * 100)));
                    if (Audio.micMuted && pct > 0)
                        Audio.toggleMicMute();
                    Audio.setMicVolume(pct);
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    text: Audio.micMuted ? "Muted" : Audio.micVolume + "%"
                    color: Audio.micMuted ? Qt.rgba(Theme.subtext.r, Theme.subtext.g, Theme.subtext.b, 0.65) : Theme.accent
                    font.family: Theme.mono
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    renderType: Text.NativeRendering
                }

                Rectangle {
                    id: micTrack

                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 8
                    radius: 4
                    color: Qt.alpha(Theme.accent, .14)
                    border.width: 1
                    border.color: win.focusSection === "input" && win.focusControl === "slider" ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.65) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)

                    Rectangle {
                        width: parent.width * micSlider.shownPct / 100
                        height: parent.height
                        radius: parent.radius
                        color: Audio.micMuted ? Theme.muted : Theme.accent

                        Behavior on width {
                            NumberAnimation {
                                duration: 90
                            }
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onPressed: function (m) {
                        micSlider.applyAt(m.x);
                    }
                    onPositionChanged: function (m) {
                        if (pressed)
                            micSlider.applyAt(m.x);
                    }
                    onWheel: function (w) {
                        Audio.changeMicVolume(w.angleDelta.y > 0 ? 5 : -5);
                    }
                }
            }

            Rectangle {
                id: micMuteButton
                readonly property bool focused: win.focusSection === "input" && win.focusControl === "mute"
                width: parent.width
                height: 28
                radius: 6
                visible: Audio.source !== null
                color: Audio.micMuted ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14) : ((micMuteArea.containsMouse || micMuteButton.focused) ? Qt.alpha(Theme.surfaceHigh, .5) : Qt.alpha(Theme.surface, .5))
                border.width: 1
                border.color: micMuteButton.focused ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.8) : ((micMuteArea.containsMouse || Audio.micMuted) ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.45) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14))

                Behavior on color {
                    ColorAnimation {
                        duration: Theme.durHover
                    }
                }

                Text {
                    anchors.centerIn: parent
                    text: Audio.micMuted ? "Unmute mic" : "Mute mic"
                    color: (micMuteArea.containsMouse || Audio.micMuted || micMuteButton.focused) ? Theme.accent : Theme.subtext
                    font.family: Theme.mono
                    font.pixelSize: 12
                    renderType: Text.NativeRendering
                }

                MouseArea {
                    id: micMuteArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Audio.toggleMicMute()
                }
            }

            Text {
                visible: !Audio.ready
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                topPadding: 4
                bottomPadding: 4
                text: "No audio output available"
                color: Qt.rgba(Theme.subtext.r, Theme.subtext.g, Theme.subtext.b, 0.65)
                font.family: Theme.mono
                font.pixelSize: 11
                renderType: Text.NativeRendering
            }
        }
    }
}
