import QtQuick
import Quickshell
import qs.services
import qs.components
import qs.theme

// Floating Now Playing window.
// Reuses the dashboard Media tab visualizer (CavaSpectrum), the seek slider
// and the shared Lyrics service. Transparent surface like the cheatsheet so
// the compositor blur shows through; one Immersive-style lyric stage with
// previous / current / next lines and a plain-text fallback.
FloatingWindow {
    id: win

    property bool shown: false
    property bool spectrumMode: false
    property bool lyricCardVisible: true
    property real curPos: 0
    property real curLen: 0
    property real lastTickAt: 0
    property real settleDeadline: 0

    readonly property var player: Media.player
    readonly property bool active: Media.active
    readonly property bool playing: Media.playing

    readonly property string playerName: {
        if (!win.player)
            return "";
        var name = win.player.identity || win.player.dbusName || "";
        return String(name).replace(/^org\.mpris\.MediaPlayer2\./, "");
    }

    readonly property string trackTitle: win.active ? (Media.title.length > 0 ? Media.title : "Unknown track") : "No media playing"
    readonly property string trackArtist: win.active ? (Media.artist.length > 0 ? Media.artist : "Unknown artist") : "Start playback in any MPRIS player"
    readonly property string trackAlbum: win.active ? Media.album : ""

    readonly property string artSource: {
        if (Media.artUrl.length > 0)
            return Media.artUrl;

        var url = String(Media.trackUrl || "");
        var match = url.match(/[?&]v=([A-Za-z0-9_-]{11})/);
        if (!match)
            match = url.match(/youtu\.be\/([A-Za-z0-9_-]{11})/);
        return match ? "https://i.ytimg.com/vi/" + match[1] + "/mqdefault.jpg" : "";
    }

    readonly property real shownPos: win.curLen > 0 ? Math.min(win.curPos, win.curLen) : win.curPos
    readonly property real progress: win.curLen > 0 ? Math.max(0, Math.min(1, win.shownPos / win.curLen)) : 0

    readonly property bool compactHeight: mainArea.height > 0 && mainArea.height < 220
    readonly property real coverSize: {
        if (mainArea.width <= 0 || mainArea.height <= 0)
            return 220;
        var widthBudget = Math.max(110, Math.min(300, mainArea.width * 0.30));
        if (win.compactHeight)
            return Math.max(56, Math.min(150, widthBudget, mainArea.height - 96));
        return Math.max(110, Math.min(widthBudget, mainArea.height - 175));
    }
    readonly property real leftWidth: win.coverSize
    readonly property real transportScale: win.coverSize > 0 ? Math.max(0, Math.min(1, win.coverSize / 210)) : 1
    readonly property int transportSmallSize: Math.floor(34 * win.transportScale)
    readonly property int transportPlaySize: Math.floor(42 * win.transportScale)
    readonly property int transportSpacing: Math.floor(8 * win.transportScale)
    readonly property int transportRadius: Math.max(2, Math.round(8 * win.transportScale))
    readonly property int transportIconSize: Math.max(8, Math.round(16 * win.transportScale))
    readonly property int transportSkipIconSize: Math.max(9, Math.round(17 * win.transportScale))
    readonly property int playIconSize: Math.max(10, Math.round(22 * win.transportScale))

    readonly property int lyricCurrentSize: Math.max(19, Math.min(32, Math.round(win.width * 0.026)))
    readonly property int lyricSideSize: Math.max(13, Math.min(18, Math.round(win.width * 0.0145)))
    readonly property int plainFontSize: Math.max(11, Math.min(15, Math.round(win.width * 0.0125)))

    readonly property bool showLyricsStage: {
        if (Lyrics.state !== "ready" || Lyrics.instrumental)
            return false;
        if (Lyrics.synced)
            return Lyrics.lines && Lyrics.lines.length > 0;
        return Lyrics.plainLines && Lyrics.plainLines.length > 0;
    }
    readonly property bool showRetry: Lyrics.state === "notfound" || Lyrics.state === "error"

    readonly property int lyricIndex: {
        if (!win.showLyricsStage || !Lyrics.synced)
            return -1;
        var lines = Lyrics.lines || [];
        if (lines.length === 0)
            return -1;
        var pos = win.shownPos + 0.12;
        var idx = 0;
        for (var i = 0; i < lines.length; ++i) {
            if ((Number(lines[i].time) || 0) <= pos)
                idx = i;
            else
                break;
        }
        return idx;
    }

    function lyricDisplay(line) {
        if (!line)
            return "";
        var text = String(line.text || "").trim();
        return text.length > 0 ? text : "♪";
    }

    readonly property string prevLyricText: {
        if (win.lyricIndex <= 0 || !Lyrics.lines)
            return "";
        return win.lyricDisplay(Lyrics.lines[win.lyricIndex - 1]);
    }
    readonly property string currentLyricText: {
        if (win.lyricIndex < 0 || !Lyrics.lines || win.lyricIndex >= Lyrics.lines.length)
            return "";
        return win.lyricDisplay(Lyrics.lines[win.lyricIndex]);
    }
    readonly property string nextLyricText: {
        if (win.lyricIndex < 0 || !Lyrics.lines || win.lyricIndex + 1 >= Lyrics.lines.length)
            return "";
        return win.lyricDisplay(Lyrics.lines[win.lyricIndex + 1]);
    }

    readonly property string statusText: {
        if (!win.active)
            return "NO MEDIA";
        return win.playing ? "PLAYING" : "PAUSED";
    }

    readonly property string stageIcon: {
        if (!win.active)
            return "music_note";
        if (Lyrics.state === "loading")
            return "lyrics";
        if (Lyrics.state === "notfound")
            return "search_off";
        if (Lyrics.state === "error")
            return "sync";
        if (Lyrics.state === "ready" && Lyrics.instrumental)
            return "graphic_eq";
        return "music_note";
    }
    readonly property string stageTitle: {
        if (!win.active)
            return "Nothing playing";
        if (Lyrics.state === "loading")
            return "Searching for lyrics…";
        if (Lyrics.state === "notfound")
            return "No lyrics found";
        if (Lyrics.state === "error")
            return "Lyrics unavailable";
        if (Lyrics.state === "ready" && Lyrics.instrumental)
            return "Instrumental";
        return "Waiting for lyrics…";
    }
    readonly property string stageHint: {
        if (!win.active)
            return "Start playback in any MPRIS player to see lyrics and visuals.";
        if (Lyrics.state === "loading")
            return "Checking local .lrc files, LRCLIB and lyrics.ovh";
        if (Lyrics.state === "notfound")
            return "No synced or plain lyrics were found for this track.";
        if (Lyrics.state === "error")
            return Lyrics.message.length > 0 ? Lyrics.message : "Could not reach the lyrics service.";
        if (Lyrics.state === "ready" && Lyrics.instrumental)
            return "No lyrics for this track — enjoy the music.";
        return win.trackTitle + " · " + win.trackArtist;
    }

    readonly property string footerSource: {
        if (Lyrics.state === "ready") {
            var lines = Lyrics.lineCount;
            var suffix = lines > 0 ? " · " + lines + (lines === 1 ? " line" : " lines") : "";
            return Lyrics.sourceLabel + suffix;
        }
        if (Lyrics.state === "loading")
            return "SEARCHING LYRIC SOURCES…";
        if (Lyrics.state === "notfound")
            return "NO LYRICS FOUND";
        if (Lyrics.state === "error")
            return "LYRICS UNAVAILABLE";
        if (!win.active)
            return "NO ACTIVE MEDIA";
        return "NSHELL NOW PLAYING";
    }

    function fmtTime(seconds) {
        var s = Math.max(0, Math.floor(Number(seconds) || 0));
        var m = Math.floor(s / 60);
        var sec = s % 60;
        return m + ":" + (sec < 10 ? "0" + sec : String(sec));
    }

    function syncLength() {
        if (!win.player || win.player.lengthSupported === false)
            return;

        var len = Number(win.player.length) || 0;
        if (!isFinite(len) || len <= 0)
            return;

        if (win.curLen <= 0 || len > win.curLen + 0.5)
            win.curLen = len;
    }

    function resetTrackProgress() {
        var now = Date.now();
        win.curPos = 0;
        win.curLen = 0;
        win.lastTickAt = now;
        win.settleDeadline = win.playing ? now + 1200 : 0;
        win.syncLength();
    }

    function seekTo(fraction) {
        if (!win.player || !win.player.canSeek || win.player.positionSupported === false)
            return;

        win.syncLength();
        if (win.curLen <= 0)
            return;

        var f = Number(fraction) || 0;
        var target = Math.max(0, Math.min(1, f)) * win.curLen;
        win.settleDeadline = 0;
        win.curPos = target;
        win.lastTickAt = Date.now();
        win.player.position = target;
    }

    function syncPosition() {
        if (!win.player)
            return;

        var now = Date.now();
        var elapsed = win.lastTickAt > 0 ? Math.max(0, Math.min((now - win.lastTickAt) / 1000, 1.0)) : 0;
        win.lastTickAt = now;
        win.syncLength();

        var cap = win.curLen > 0 ? win.curLen : 1e12;
        var supported = win.player.positionSupported !== false;

        if (!supported) {
            if (win.playing)
                win.curPos = Math.min(cap, win.curPos + elapsed);
            return;
        }

        var p = Math.max(0, Number(win.player.position) || 0);

        if (win.settleDeadline > 0) {
            if (now < win.settleDeadline) {
                var expected = win.curPos + (win.playing ? elapsed : 0);
                if (Math.abs(p - expected) <= 1.0) {
                    win.settleDeadline = 0;
                } else {
                    win.curPos = Math.min(cap, expected);
                    return;
                }
            } else {
                win.settleDeadline = 0;
            }
        }

        win.curPos = win.curLen > 0 ? Math.min(p, win.curLen) : p;
    }

    function openVisualizer() {
        win.shown = true;
        focusTimer.restart();
        win.lastTickAt = Date.now();
        win.syncPosition();
        return true;
    }

    function closeVisualizer() {
        win.shown = false;
        return true;
    }

    function toggle() {
        if (win.shown)
            win.closeVisualizer();
        else
            win.openVisualizer();
        return win.shown;
    }

    title: win.spectrumMode ? "Now Playing Spectrum" : "Now Playing"
    implicitWidth: 1180
    implicitHeight: 760
    // Keep the default-mode layout (lyrics shown or hidden) intact.
    minimumSize: Qt.size(480, 560)
    color: "transparent"
    visible: win.shown

    onShownChanged: {
        Lyrics.enabled = win.shown;
        if (win.shown) {
            win.lastTickAt = Date.now();
            win.syncPosition();
            focusTimer.restart();
        } else {
            win.spectrumMode = false;
            win.lyricCardVisible = true;
        }
    }

    onClosed: {
        win.shown = false;
        win.spectrumMode = false;
        win.lyricCardVisible = true;
    }

    Timer {
        id: focusTimer
        interval: 60
        repeat: false
        onTriggered: {
            if (win.shown)
                contentRoot.forceActiveFocus();
        }
    }

    Timer {
        interval: 250
        repeat: true
        running: win.visible && win.active
        triggeredOnStart: true
        onTriggered: win.syncPosition()
    }

    Connections {
        target: Media

        function onTrackKeyChanged() {
            win.resetTrackProgress();
        }

        function onPlayingChanged() {
            win.lastTickAt = Date.now();
            if (win.visible && win.active)
                win.syncPosition();
        }

        function onActiveChanged() {
            win.settleDeadline = 0;
            win.lastTickAt = Date.now();
            if (!win.active) {
                win.curPos = 0;
                win.curLen = 0;
            } else if (win.visible) {
                win.syncPosition();
            }
        }
    }

    Rectangle {
        id: surface
        anchors.fill: parent
        color: Qt.alpha(Theme.bg, 0.6)
        clip: true

        // // Cover art wash behind the translucent surface.
        // Image {
        //     id: backdrop
        //     anchors.fill: parent
        //     source: win.artSource
        //     fillMode: Image.PreserveAspectCrop
        //     asynchronous: true
        //     cache: true
        //     opacity: win.active && status === Image.Ready ? 0.16 : 0
        //
        //     Behavior on opacity {
        //         NumberAnimation {
        //             duration: Theme.anim
        //         }
        //     }
        // }

        // Rectangle {
        //     anchors.fill: parent
        //     gradient: Gradient {
        //         orientation: Gradient.Vertical
        //         GradientStop {
        //             position: 0.0
        //             color: Qt.alpha(Theme.bg, 0.18)
        //         }
        //         GradientStop {
        //             position: 0.5
        //             color: Qt.alpha(Theme.bg, 0.42)
        //         }
        //         GradientStop {
        //             position: 1.0
        //             color: Qt.alpha(Theme.bg, 0.72)
        //         }
        //     }
        // }

        // Warm accent wash across the header, matching the cheatsheet.
        Rectangle {
            visible: !win.spectrumMode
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
            visible: !win.spectrumMode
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
                    win.closeVisualizer();
                    event.accepted = true;
                } else if (event.key === Qt.Key_V) {
                    win.spectrumMode = !win.spectrumMode;
                    event.accepted = true;
                } else if (event.key === Qt.Key_Q && win.spectrumMode) {
                    win.spectrumMode = false;
                    event.accepted = true;
                } else if (event.key === Qt.Key_T && !win.spectrumMode) {
                    win.lyricCardVisible = !win.lyricCardVisible;
                    event.accepted = true;
                } else if (event.key === Qt.Key_Space) {
                    Media.toggle();
                    event.accepted = true;
                } else if (event.key === Qt.Key_H || event.key === Qt.Key_Left) {
                    Media.previous();
                    event.accepted = true;
                } else if (event.key === Qt.Key_L || event.key === Qt.Key_Right) {
                    Media.next();
                    event.accepted = true;
                } else if (event.key === Qt.Key_S) {
                    Media.toggleShuffle();
                    event.accepted = true;
                } else if (event.key === Qt.Key_O) {
                    Media.cycleLoop();
                    event.accepted = true;
                } else if (event.key === Qt.Key_R) {
                    Lyrics.retry();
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
                visible: !win.spectrumMode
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
                        text: win.playing ? "graphic_eq" : "music_note"
                        font.pixelSize: 22
                        color: Theme.accent
                        fill: 0
                    }
                }

                Column {
                    anchors.left: headerIcon.right
                    anchors.leftMargin: 12
                    anchors.right: rightCluster.left
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    Row {
                        spacing: 9

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "NOW PLAYING"
                            color: Theme.textSoft
                            font.family: Theme.mono
                            font.pixelSize: 17
                            font.weight: Font.Medium
                            font.letterSpacing: 2.0
                            renderType: Text.NativeRendering
                        }

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: stateRow.implicitWidth + 16
                            height: 18
                            radius: 9
                            color: win.playing ? Qt.alpha(Theme.accent, 0.14) : Qt.alpha(Theme.surfaceHigh, 0.30)
                            border.width: 1
                            border.color: win.playing ? Qt.alpha(Theme.accent, 0.34) : Qt.alpha(Theme.accent, 0.14)

                            Behavior on color {
                                ColorAnimation {
                                    duration: Theme.durHover
                                }
                            }

                            Row {
                                id: stateRow
                                anchors.centerIn: parent
                                spacing: 5

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 5
                                    height: 5
                                    radius: 2.5
                                    color: win.playing ? Theme.accent : Qt.alpha(Theme.subtext, 0.55)
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: win.statusText
                                    color: win.playing ? Theme.accent : Qt.alpha(Theme.subtext, 0.85)
                                    font.family: Theme.mono
                                    font.pixelSize: 9
                                    font.weight: Font.Medium
                                    font.letterSpacing: 0.9
                                    renderType: Text.NativeRendering
                                }
                            }
                        }
                    }

                    Text {
                        width: parent.width
                        text: win.active ? (win.trackTitle + " · " + win.trackArtist) : "No active media session"
                        color: Qt.alpha(Theme.subtext, 0.74)
                        font.family: Theme.mono
                        font.pixelSize: 10
                        elide: Text.ElideRight
                        renderType: Text.NativeRendering
                    }
                }

                Row {
                    id: rightCluster
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10

                    Rectangle {
                        visible: win.active && win.playerName.length > 0
                        anchors.verticalCenter: parent.verticalCenter
                        width: playerLabel.implicitWidth + 16
                        height: 22
                        radius: 7
                        color: Qt.alpha(Theme.surfaceHigh, 0.26)
                        border.width: 1
                        border.color: Qt.alpha(Theme.accent, 0.12)

                        Text {
                            id: playerLabel
                            anchors.centerIn: parent
                            text: win.playerName.toUpperCase()
                            color: Qt.alpha(Theme.subtext, 0.82)
                            font.family: Theme.mono
                            font.pixelSize: 9
                            font.letterSpacing: 0.8
                            renderType: Text.NativeRendering
                        }
                    }

                    Item {
                        id: lyricToggleButton
                        visible: !win.spectrumMode
                        anchors.verticalCenter: parent.verticalCenter
                        width: 30
                        height: 30

                        Rectangle {
                            anchors.fill: parent
                            radius: 8
                            color: lyricToggleMouse.containsMouse ? Qt.alpha(Theme.accent, 0.18) : (win.lyricCardVisible ? Qt.alpha(Theme.accent, 0.16) : Qt.alpha(Theme.surfaceHigh, 0.26))
                            border.width: 1
                            border.color: lyricToggleMouse.containsMouse ? Qt.alpha(Theme.accent, 0.55) : Qt.alpha(Theme.accent, win.lyricCardVisible ? 0.45 : 0.14)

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
                            text: "lyrics"
                            font.pixelSize: 15
                            fill: 0
                            color: win.lyricCardVisible ? Theme.accent : Qt.alpha(Theme.subtext, 0.85)

                            Behavior on color {
                                ColorAnimation {
                                    duration: Theme.durHover
                                }
                            }
                        }

                        MouseArea {
                            id: lyricToggleMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                win.lyricCardVisible = !win.lyricCardVisible;
                                contentRoot.forceActiveFocus();
                            }
                        }
                    }

                    Item {
                        id: spectrumModeButton
                        anchors.verticalCenter: parent.verticalCenter
                        width: 30
                        height: 30

                        Rectangle {
                            anchors.fill: parent
                            radius: 8
                            color: spectrumModeMouse.containsMouse ? Qt.alpha(Theme.accent, 0.18) : Qt.alpha(Theme.surfaceHigh, 0.26)
                            border.width: 1
                            border.color: spectrumModeMouse.containsMouse ? Qt.alpha(Theme.accent, 0.55) : Qt.alpha(Theme.accent, 0.14)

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
                            text: "graphic_eq"
                            font.pixelSize: 15
                            fill: 0
                            color: spectrumModeMouse.containsMouse ? Theme.accent : Qt.alpha(Theme.subtext, 0.85)

                            Behavior on color {
                                ColorAnimation {
                                    duration: Theme.durHover
                                }
                            }
                        }

                        MouseArea {
                            id: spectrumModeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                win.spectrumMode = true;
                                contentRoot.forceActiveFocus();
                            }
                        }
                    }

                    Item {
                        id: closeButton
                        anchors.verticalCenter: parent.verticalCenter
                        width: 30
                        height: 30

                        Rectangle {
                            anchors.fill: parent
                            radius: 8
                            color: closeMouse.containsMouse ? Qt.alpha(Theme.urgent, 0.14) : Qt.alpha(Theme.surfaceHigh, 0.26)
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
                            onClicked: win.closeVisualizer()
                        }
                    }
                }
            }

            Rectangle {
                id: topDivider
                visible: !win.spectrumMode
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: header.bottom
                anchors.topMargin: 10
                height: 1
                color: Qt.alpha(Theme.accent, 0.14)
            }

            // ── Main area: cover + transport | lyrics ───────────────
            Item {
                id: mainArea
                visible: !win.spectrumMode
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: topDivider.bottom
                anchors.topMargin: 12
                anchors.leftMargin: 20
                anchors.rightMargin: 16
                anchors.bottom: spectrumCard.top
                anchors.bottomMargin: 10

                // Left column
                Item {
                    id: leftCol
                    readonly property real hiddenInfoWidth: Math.min(560, parent.width * 0.8)
                    readonly property real hiddenProgressWidth: Math.min(480, parent.width * 0.48)
                    readonly property real hiddenCover: {
                        var reserve = 16 + infoBlock.implicitHeight + 14 + (win.active ? progressBox.height + 10 : 0) + transportBox.height;
                        return Math.max(84, Math.min(280, mainArea.width * 0.26, mainArea.height * 0.46, mainArea.height - reserve));
                    }
                    readonly property real hiddenGroupHeight: hiddenCover + 16 + infoBlock.implicitHeight + 14 + (win.active ? progressBox.height + 10 : 0) + transportBox.height

                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: win.leftWidth

                    states: State {
                        name: "lyricsHidden"
                        when: !win.lyricCardVisible

                        AnchorChanges {
                            target: leftCol
                            anchors.top: undefined
                            anchors.bottom: undefined
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        PropertyChanges {
                            target: leftCol
                            width: parent.width
                            height: leftCol.hiddenGroupHeight
                        }

                        AnchorChanges {
                            target: coverCard
                            anchors.left: undefined
                            anchors.horizontalCenter: parent.horizontalCenter
                        }

                        PropertyChanges {
                            target: coverCard
                            width: leftCol.hiddenCover
                            height: leftCol.hiddenCover
                        }

                        AnchorChanges {
                            target: infoBlock
                            anchors.left: undefined
                            anchors.right: undefined
                            anchors.horizontalCenter: parent.horizontalCenter
                        }

                        PropertyChanges {
                            target: infoBlock
                            width: leftCol.hiddenInfoWidth
                        }

                        AnchorChanges {
                            target: progressBox
                            anchors.left: undefined
                            anchors.right: undefined
                            anchors.horizontalCenter: parent.horizontalCenter
                        }

                        PropertyChanges {
                            target: progressBox
                            width: leftCol.hiddenProgressWidth
                        }
                    }

                    transitions: Transition {
                        AnchorAnimation {
                            duration: 220
                            easing.type: Easing.OutCubic
                        }

                        NumberAnimation {
                            properties: "width,height"
                            duration: 220
                            easing.type: Easing.OutCubic
                        }
                    }

                    Rectangle {
                        id: coverCard
                        anchors.left: parent.left
                        anchors.top: parent.top
                        width: win.coverSize
                        height: win.coverSize
                        radius: win.lyricCardVisible ? 14 : 18
                        color: Qt.alpha(Theme.surface, 0.5)
                        border.width: 1
                        border.color: win.playing ? Qt.alpha(Theme.accent, win.lyricCardVisible ? 0.5 : 0.68) : Qt.alpha(Theme.accent, 0.16)
                        clip: true

                        Behavior on border.color {
                            ColorAnimation {
                                duration: Theme.durHover
                            }
                        }
                        Behavior on radius {
                            NumberAnimation {
                                duration: 220
                                easing.type: Easing.OutCubic
                            }
                        }

                        Image {
                            id: artwork
                            anchors.fill: parent
                            source: win.artSource
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                            sourceSize.width: 512
                            sourceSize.height: 512
                            visible: status === Image.Ready
                        }

                        IconText {
                            anchors.centerIn: parent
                            visible: artwork.status !== Image.Ready
                            text: "music_note"
                            font.pixelSize: Math.max(28, Math.min(52, (win.lyricCardVisible ? win.coverSize : leftCol.hiddenCover) * 0.28))
                            fill: 0
                            color: Qt.alpha(Theme.accent, 0.45)
                        }

                        Rectangle {
                            anchors.left: parent.left
                            anchors.bottom: parent.bottom
                            anchors.margins: 8
                            visible: win.active
                            width: coverStateRow.implicitWidth + 14
                            height: 20
                            radius: 5
                            color: Qt.alpha(Theme.bg, 0.78)
                            border.width: 1
                            border.color: Qt.alpha(Theme.accent, 0.35)

                            Row {
                                id: coverStateRow
                                anchors.centerIn: parent
                                spacing: 5

                                IconText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: win.playing ? "graphic_eq" : "pause"
                                    font.pixelSize: 12
                                    fill: 0
                                    color: Theme.accent
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: win.playing ? "PLAYING" : "PAUSED"
                                    color: Theme.accent
                                    font.family: Theme.mono
                                    font.pixelSize: 9
                                    font.letterSpacing: 1
                                    renderType: Text.NativeRendering
                                }
                            }
                        }
                    }

                    Column {
                        id: infoBlock
                        visible: win.lyricCardVisible ? !win.compactHeight : true
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: coverCard.bottom
                        anchors.topMargin: win.lyricCardVisible ? 12 : 16
                        spacing: win.lyricCardVisible ? 3 : 4

                        Text {
                            width: parent.width
                            text: win.trackTitle
                            color: Theme.textSoft
                            font.family: Theme.mono
                            font.pixelSize: win.lyricCardVisible ? 17 : 20
                            font.weight: Font.Medium
                            horizontalAlignment: win.lyricCardVisible ? Text.AlignLeft : Text.AlignHCenter
                            elide: Text.ElideRight
                            renderType: Text.NativeRendering
                        }

                        Text {
                            width: parent.width
                            text: win.trackArtist
                            color: Theme.subtextSoft
                            font.family: Theme.mono
                            font.pixelSize: win.lyricCardVisible ? 12 : 13
                            horizontalAlignment: win.lyricCardVisible ? Text.AlignLeft : Text.AlignHCenter
                            elide: Text.ElideRight
                            renderType: Text.NativeRendering
                        }

                        Text {
                            width: parent.width
                            visible: win.trackAlbum.length > 0 && (win.lyricCardVisible || !win.compactHeight)
                            text: win.trackAlbum
                            color: Qt.alpha(Theme.subtext, 0.72)
                            font.family: Theme.mono
                            font.pixelSize: win.lyricCardVisible ? 11 : 12
                            horizontalAlignment: win.lyricCardVisible ? Text.AlignLeft : Text.AlignHCenter
                            elide: Text.ElideRight
                            renderType: Text.NativeRendering
                        }
                    }

                    Item {
                        id: progressBox
                        visible: win.active
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: transportBox.top
                        anchors.bottomMargin: win.lyricCardVisible ? (win.compactHeight ? 4 : 8) : 10
                        height: 36

                        QuickSlider {
                            id: seekSlider
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.topMargin: 2
                            height: implicitHeight
                            variant: "seek"
                            value: win.progress
                            enabled: win.player ? win.player.canSeek : false
                            dimmed: !(win.player ? win.player.canSeek : false)
                            showKnob: win.curLen > 0
                            trackColor: Qt.alpha(Theme.subtext, 0.22)
                            trackHeight: 4

                            onMoved: function (fraction) {
                                win.seekTo(fraction);
                            }
                        }

                        Text {
                            anchors.left: parent.left
                            anchors.bottom: parent.bottom
                            text: win.fmtTime(win.shownPos)
                            color: Theme.subtextSoft
                            font.family: Theme.mono
                            font.pixelSize: 10
                            renderType: Text.NativeRendering
                        }

                        Text {
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            text: win.curLen > 0 ? win.fmtTime(win.curLen) : "LIVE"
                            color: Theme.subtextSoft
                            font.family: Theme.mono
                            font.pixelSize: 10
                            renderType: Text.NativeRendering
                        }
                    }

                    Item {
                        id: transportBox
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: 42

                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: win.transportSpacing

                            Rectangle {
                                id: shuffleButton
                                readonly property bool usable: Media.shuffleSupported
                                readonly property bool on: Media.shuffleEnabled

                                anchors.verticalCenter: parent.verticalCenter
                                width: win.transportSmallSize
                                height: win.transportSmallSize
                                radius: win.transportRadius
                                color: !shuffleButton.usable ? Qt.alpha(Theme.surface, .22) : (shuffleArea.containsMouse ? Qt.alpha(Theme.surfaceHigh, .5) : (shuffleButton.on ? Qt.alpha(Theme.accent, 0.16) : Qt.alpha(Theme.surface, .22)))
                                border.width: 1
                                border.color: !shuffleButton.usable ? Qt.alpha(Theme.accent, 0.10) : (shuffleArea.containsMouse ? Qt.alpha(Theme.accent, 0.6) : Qt.alpha(Theme.accent, shuffleButton.on ? 0.5 : 0.16))

                                Behavior on color {
                                    ColorAnimation {
                                        duration: Theme.durHover
                                    }
                                }

                                IconText {
                                    anchors.centerIn: parent
                                    text: "shuffle"
                                    font.pixelSize: win.transportIconSize
                                    fill: shuffleButton.on ? 1 : 0
                                    color: !shuffleButton.usable ? Qt.alpha(Theme.subtext, 0.35) : (shuffleButton.on ? Theme.accent : Theme.textSoft)
                                }

                                MouseArea {
                                    id: shuffleArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: shuffleButton.usable
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: Media.toggleShuffle()
                                }
                            }

                            Rectangle {
                                id: prevButton
                                readonly property bool usable: win.player ? win.player.canGoPrevious : false

                                anchors.verticalCenter: parent.verticalCenter
                                width: win.transportSmallSize
                                height: win.transportSmallSize
                                radius: win.transportRadius
                                color: !prevButton.usable ? Qt.alpha(Theme.surface, .22) : (prevArea.containsMouse ? Qt.alpha(Theme.surfaceHigh, .5) : Qt.alpha(Theme.surface, .22))
                                border.width: 1
                                border.color: !prevButton.usable ? Qt.alpha(Theme.accent, 0.10) : (prevArea.containsMouse ? Qt.alpha(Theme.accent, 0.6) : Qt.alpha(Theme.accent, 0.16))

                                Behavior on color {
                                    ColorAnimation {
                                        duration: Theme.durHover
                                    }
                                }

                                IconText {
                                    anchors.centerIn: parent
                                    text: "skip_previous"
                                    font.pixelSize: win.transportSkipIconSize
                                    fill: 0
                                    color: prevButton.usable ? Theme.textSoft : Qt.alpha(Theme.subtext, 0.35)
                                }

                                MouseArea {
                                    id: prevArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: prevButton.usable
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: Media.previous()
                                }
                            }

                            Rectangle {
                                id: playButton
                                readonly property bool usable: win.player ? win.player.canTogglePlaying : false

                                width: win.transportPlaySize
                                height: win.transportPlaySize
                                radius: win.transportRadius
                                color: !playButton.usable ? Qt.alpha(Theme.surface, .22) : (playArea.containsMouse ? Qt.alpha(Theme.surfaceHigh, .5) : Qt.alpha(Theme.accent, 0.16))
                                border.width: 1
                                border.color: !playButton.usable ? Qt.alpha(Theme.accent, 0.10) : (playArea.containsMouse ? Qt.alpha(Theme.accent, 0.6) : Qt.alpha(Theme.accent, 0.45))

                                Behavior on color {
                                    ColorAnimation {
                                        duration: Theme.durHover
                                    }
                                }

                                IconText {
                                    anchors.centerIn: parent
                                    text: win.playing ? "pause" : "play_arrow"
                                    font.pixelSize: win.playIconSize
                                    fill: 0
                                    color: playButton.usable ? Theme.accent : Qt.alpha(Theme.subtext, 0.35)
                                }

                                MouseArea {
                                    id: playArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: playButton.usable
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: Media.toggle()
                                }
                            }

                            Rectangle {
                                id: nextButton
                                readonly property bool usable: win.player ? win.player.canGoNext : false

                                anchors.verticalCenter: parent.verticalCenter
                                width: win.transportSmallSize
                                height: win.transportSmallSize
                                radius: win.transportRadius
                                color: !nextButton.usable ? Qt.alpha(Theme.surface, .22) : (nextArea.containsMouse ? Qt.alpha(Theme.surfaceHigh, .5) : Qt.alpha(Theme.surface, .22))
                                border.width: 1
                                border.color: !nextButton.usable ? Qt.alpha(Theme.accent, 0.10) : (nextArea.containsMouse ? Qt.alpha(Theme.accent, 0.6) : Qt.alpha(Theme.accent, 0.16))

                                Behavior on color {
                                    ColorAnimation {
                                        duration: Theme.durHover
                                    }
                                }

                                IconText {
                                    anchors.centerIn: parent
                                    text: "skip_next"
                                    font.pixelSize: win.transportSkipIconSize
                                    fill: 0
                                    color: nextButton.usable ? Theme.textSoft : Qt.alpha(Theme.subtext, 0.35)
                                }

                                MouseArea {
                                    id: nextArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: nextButton.usable
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: Media.next()
                                }
                            }

                            Rectangle {
                                id: loopButton
                                readonly property bool usable: Media.loopSupported
                                readonly property string mode: Media.loopMode
                                readonly property bool on: loopButton.mode !== "none"

                                anchors.verticalCenter: parent.verticalCenter
                                width: win.transportSmallSize
                                height: win.transportSmallSize
                                radius: win.transportRadius
                                color: !loopButton.usable ? Qt.alpha(Theme.surface, .22) : (loopArea.containsMouse ? Qt.alpha(Theme.surfaceHigh, .5) : (loopButton.on ? Qt.alpha(Theme.accent, 0.16) : Qt.alpha(Theme.surface, .22)))
                                border.width: 1
                                border.color: !loopButton.usable ? Qt.alpha(Theme.accent, 0.10) : (loopArea.containsMouse ? Qt.alpha(Theme.accent, 0.6) : Qt.alpha(Theme.accent, loopButton.on ? 0.5 : 0.16))

                                Behavior on color {
                                    ColorAnimation {
                                        duration: Theme.durHover
                                    }
                                }

                                IconText {
                                    anchors.centerIn: parent
                                    text: loopButton.mode === "track" ? "repeat_one" : "repeat"
                                    font.pixelSize: win.transportIconSize
                                    fill: loopButton.on ? 1 : 0
                                    color: !loopButton.usable ? Qt.alpha(Theme.subtext, 0.35) : (loopButton.on ? Theme.accent : Theme.textSoft)
                                }

                                MouseArea {
                                    id: loopArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: loopButton.usable
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: Media.cycleLoop()
                                }
                            }
                        }
                    }
                }

                // Right column: lyric stage
                Rectangle {
                    id: lyricPanel
                    visible: win.lyricCardVisible || opacity > 0.01
                    enabled: win.lyricCardVisible
                    opacity: win.lyricCardVisible ? 1 : 0
                    anchors.left: leftCol.right
                    anchors.leftMargin: 16
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    radius: 14
                    color: Qt.alpha(Theme.surface, 0.28)
                    border.width: 1
                    border.color: Qt.alpha(Theme.accent, 0.12)
                    clip: true

                    Behavior on opacity {
                        NumberAnimation {
                            duration: Theme.durHover
                            easing.type: Easing.OutCubic
                        }
                    }

                    Item {
                        id: lyricHeader
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.leftMargin: 16
                        anchors.rightMargin: 16
                        anchors.topMargin: 12
                        height: 20

                        Text {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            text: "LYRICS"
                            color: Theme.subtextSoft
                            font.family: Theme.mono
                            font.pixelSize: 10
                            font.letterSpacing: 1
                            renderType: Text.NativeRendering
                        }

                        Rectangle {
                            visible: Lyrics.state === "ready" || Lyrics.state === "loading"
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: sourceRow.implicitWidth + 16
                            height: 20
                            radius: 10
                            color: Qt.alpha(Theme.accent, 0.10)
                            border.width: 1
                            border.color: Qt.alpha(Theme.accent, 0.26)

                            Row {
                                id: sourceRow
                                anchors.centerIn: parent
                                spacing: 5

                                IconText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: Lyrics.state === "ready" ? (Lyrics.instrumental ? "graphic_eq" : (Lyrics.synced ? "sync" : "lyrics")) : "search"
                                    font.pixelSize: 11
                                    fill: 0
                                    color: Qt.alpha(Theme.accent, 0.9)
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: Lyrics.state === "ready" ? Lyrics.sourceLabel : "SEARCHING"
                                    color: Qt.alpha(Theme.accent, 0.88)
                                    font.family: Theme.mono
                                    font.pixelSize: 9
                                    font.weight: Font.Medium
                                    font.letterSpacing: 0.7
                                    renderType: Text.NativeRendering
                                }
                            }
                        }
                    }

                    Rectangle {
                        id: lyricDivider
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: lyricHeader.bottom
                        anchors.leftMargin: 16
                        anchors.rightMargin: 16
                        anchors.topMargin: 10
                        height: 1
                        color: Qt.alpha(Theme.accent, 0.10)
                    }

                    Item {
                        id: lyricStage
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: lyricDivider.bottom
                        anchors.bottom: parent.bottom
                        anchors.leftMargin: 18
                        anchors.rightMargin: 18
                        anchors.topMargin: 8
                        anchors.bottomMargin: 12

                        // Synced lyric lines
                        Item {
                            id: syncedStage
                            anchors.fill: parent
                            visible: win.showLyricsStage && Lyrics.synced

                            Column {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: Math.max(8, Math.min(18, lyricStage.height * 0.045))

                                AnimatedLyricText {
                                    width: parent.width
                                    visible: win.prevLyricText.length > 0
                                    text: win.prevLyricText
                                    snapKey: Lyrics.loadedKey
                                    color: Qt.alpha(Theme.subtext, 0.52)
                                    fontFamily: Theme.mono
                                    pixelSize: win.lyricSideSize
                                    maximumLineCount: 2
                                    lineHeight: 1.15
                                    durationOut: 150
                                    durationIn: 220
                                    shiftOut: 4
                                    shiftIn: 6
                                    scaleFrom: 1.0
                                    scaleToOut: 1.0
                                }

                                AnimatedLyricText {
                                    id: currentLyricText

                                    width: parent.width
                                    text: win.currentLyricText
                                    snapKey: Lyrics.loadedKey
                                    color: Theme.accent
                                    fontFamily: Theme.mono
                                    pixelSize: win.lyricCurrentSize
                                    fontWeight: Font.Bold
                                    maximumLineCount: 4
                                    lineHeight: 1.12
                                    durationOut: 180
                                    durationIn: 360
                                    shiftOut: 12
                                    shiftIn: 14
                                    scaleFrom: 0.94
                                    scaleToOut: 0.985
                                }

                                AnimatedLyricText {
                                    width: parent.width
                                    visible: win.nextLyricText.length > 0
                                    text: win.nextLyricText
                                    snapKey: Lyrics.loadedKey
                                    color: Qt.alpha(Theme.text, 0.58)
                                    fontFamily: Theme.mono
                                    pixelSize: win.lyricSideSize
                                    maximumLineCount: 2
                                    lineHeight: 1.15
                                    durationOut: 150
                                    durationIn: 220
                                    shiftOut: 4
                                    shiftIn: 6
                                    scaleFrom: 1.0
                                    scaleToOut: 1.0
                                }
                            }
                        }

                        // Plain (unsynced) lyrics
                        Flickable {
                            id: plainStage
                            anchors.fill: parent
                            visible: win.showLyricsStage && !Lyrics.synced
                            clip: true
                            contentWidth: width
                            contentHeight: Math.max(height, plainColumn.implicitHeight + 24)
                            boundsBehavior: Flickable.StopAtBounds
                            flickableDirection: Flickable.VerticalFlick
                            interactive: contentHeight > height

                            Column {
                                id: plainColumn
                                x: 4
                                y: Math.max(8, (plainStage.height - implicitHeight) / 2)
                                width: plainStage.width - 8
                                spacing: 9

                                Repeater {
                                    model: Lyrics.plainLines

                                    delegate: Text {
                                        required property var modelData

                                        width: plainColumn.width
                                        text: String(modelData || "")
                                        color: Qt.alpha(Theme.text, 0.86)
                                        font.family: Theme.mono
                                        font.pixelSize: win.plainFontSize
                                        horizontalAlignment: Text.AlignHCenter
                                        wrapMode: Text.WordWrap
                                        lineHeight: 1.28
                                        renderType: Text.NativeRendering
                                    }
                                }
                            }
                        }

                        // Thin scroll indicator for plain lyrics
                        Rectangle {
                            visible: plainStage.visible && plainStage.contentHeight > plainStage.height + 1
                            width: 3
                            radius: 1.5
                            color: Qt.alpha(Theme.accent, 0.45)
                            height: Math.min(plainStage.height, Math.max(26, plainStage.height * plainStage.height / Math.max(1, plainStage.contentHeight)))
                            x: lyricStage.width - 3
                            y: plainStage.y + (plainStage.height - height) * Math.max(0, Math.min(1, plainStage.contentY / Math.max(1, plainStage.contentHeight - plainStage.height)))
                        }

                        // Loading / empty / error / instrumental states
                        Item {
                            id: statusStage
                            anchors.fill: parent
                            visible: !win.showLyricsStage

                            Column {
                                anchors.centerIn: parent
                                width: Math.min(430, parent.width)
                                spacing: 11

                                Rectangle {
                                    id: stateIconTile
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: 68
                                    height: 68
                                    radius: 18
                                    color: Qt.alpha(Theme.accent, 0.08)
                                    border.width: 1
                                    border.color: Qt.alpha(Theme.accent, 0.20)

                                    IconText {
                                        anchors.centerIn: parent
                                        text: win.stageIcon
                                        font.pixelSize: 30
                                        fill: 0
                                        color: Qt.alpha(Theme.accent, 0.72)
                                    }
                                }

                                Text {
                                    width: parent.width
                                    text: win.stageTitle
                                    color: Theme.textSoft
                                    font.family: Theme.mono
                                    font.pixelSize: 15
                                    font.weight: Font.Medium
                                    horizontalAlignment: Text.AlignHCenter
                                    wrapMode: Text.WordWrap
                                    renderType: Text.NativeRendering
                                }

                                Text {
                                    width: parent.width
                                    text: win.stageHint
                                    color: Qt.alpha(Theme.subtext, 0.72)
                                    font.family: Theme.mono
                                    font.pixelSize: 10
                                    horizontalAlignment: Text.AlignHCenter
                                    wrapMode: Text.WordWrap
                                    lineHeight: 1.25
                                    renderType: Text.NativeRendering
                                }

                                Rectangle {
                                    id: retryButton
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    visible: win.showRetry
                                    width: retryRow.implicitWidth + 28
                                    height: 32
                                    radius: 8
                                    color: retryMouse.containsMouse ? Qt.alpha(Theme.accent, 0.20) : Qt.alpha(Theme.accent, 0.12)
                                    border.width: 1
                                    border.color: retryMouse.containsMouse ? Qt.alpha(Theme.accent, 0.55) : Qt.alpha(Theme.accent, 0.28)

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

                                    Row {
                                        id: retryRow
                                        anchors.centerIn: parent
                                        spacing: 7

                                        IconText {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "refresh"
                                            font.pixelSize: 14
                                            fill: 0
                                            color: Theme.accent
                                        }

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "Try again"
                                            color: Theme.accent
                                            font.family: Theme.mono
                                            font.pixelSize: 10
                                            font.weight: Font.Medium
                                            renderType: Text.NativeRendering
                                        }
                                    }

                                    MouseArea {
                                        id: retryMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            Lyrics.retry();
                                            contentRoot.forceActiveFocus();
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ── Spectrum card (same CavaSpectrum as Media tab) ──────
            Rectangle {
                id: spectrumCard
                visible: !win.spectrumMode
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: footer.top
                anchors.leftMargin: 20
                anchors.rightMargin: 16
                anchors.bottomMargin: 8
                height: 144
                radius: 12
                color: Qt.alpha(Theme.surface, 0.30)
                border.width: 1
                border.color: Qt.alpha(Theme.accent, 0.12)

                Item {
                    id: spectrumHeader
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    anchors.topMargin: 10
                    height: 18

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "SPECTRUM"
                        color: Theme.subtextSoft
                        font.family: Theme.mono
                        font.pixelSize: 10
                        font.letterSpacing: 1
                        renderType: Text.NativeRendering
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 6
                            height: 6
                            radius: 3
                            color: win.playing ? Theme.accent : Qt.alpha(Theme.subtext, 0.45)

                            Behavior on color {
                                ColorAnimation {
                                    duration: Theme.durHover
                                }
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: win.playing ? "CAVA · LIVE" : "CAVA · IDLE"
                            color: win.playing ? Theme.accent : Theme.subtextSoft
                            font.family: Theme.mono
                            font.pixelSize: 10
                            font.letterSpacing: 1
                            renderType: Text.NativeRendering
                        }
                    }
                }

                CavaSpectrum {
                    id: spectrum
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: spectrumHeader.bottom
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    anchors.topMargin: 4
                    anchors.bottomMargin: 8
                    bands: 28
                    framerate: 60
                    active: win.visible && win.shown && !win.spectrumMode
                    playing: win.playing
                }
            }

            // ── Footer ──────────────────────────────────────────────
            Item {
                id: footer
                visible: !win.spectrumMode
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

                Text {
                    anchors.left: parent.left
                    anchors.right: footerKeys.left
                    anchors.rightMargin: 14
                    anchors.top: parent.top
                    anchors.topMargin: 6
                    text: win.footerSource
                    color: Lyrics.state === "ready" ? Qt.alpha(Theme.accent, 0.78) : Qt.alpha(Theme.subtext, 0.58)
                    font.family: Theme.mono
                    font.pixelSize: 9
                    font.letterSpacing: 0.5
                    elide: Text.ElideRight
                    renderType: Text.NativeRendering
                }

                Text {
                    id: footerKeys
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.topMargin: 6
                    width: Math.min(implicitWidth, footer.width * 0.58)
                    horizontalAlignment: Text.AlignRight
                    text: "Space play · H/L track · S shuffle · O loop · R retry · T lyrics · V spectrum · Esc close"
                    color: Qt.alpha(Theme.subtext, 0.52)
                    font.family: Theme.mono
                    font.pixelSize: 9
                    elide: Text.ElideLeft
                    renderType: Text.NativeRendering
                }
            }

            // ── Spectrum-only mode ──────────────────────────────────
            CavaSpectrum {
                id: fullSpectrum
                visible: win.spectrumMode
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                anchors.bottomMargin: 10
                z: 10
                bands: 28
                framerate: 60
                active: win.visible && win.shown && win.spectrumMode
                playing: win.playing
            }

            MouseArea {
                visible: win.spectrumMode
                anchors.fill: parent
                z: 11
                acceptedButtons: Qt.LeftButton
                cursorShape: Qt.OpenHandCursor
                onPressed: {
                    contentRoot.forceActiveFocus();
                    win.startSystemMove();
                }
            }
        }
    }

    SequentialAnimation {
        id: statePulse
        running: win.shown && Lyrics.state === "loading"
        loops: Animation.Infinite

        NumberAnimation {
            target: stateIconTile
            property: "opacity"
            to: 0.45
            duration: 650
            easing.type: Easing.InOutSine
        }

        NumberAnimation {
            target: stateIconTile
            property: "opacity"
            to: 1.0
            duration: 650
            easing.type: Easing.InOutSine
        }

        onRunningChanged: {
            if (!running)
                stateIconTile.opacity = 1.0;
        }
    }
}
