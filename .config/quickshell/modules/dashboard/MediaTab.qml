import QtQuick
import qs.services
import qs.components
import qs.theme

Item {
    id: root

    readonly property var player: Media.player
    readonly property bool active: Media.active
    readonly property bool playing: Media.playing

    readonly property string playerName: {
        if (!root.player)
            return "";
        var name = root.player.identity || root.player.dbusName || "";
        return String(name).replace(/^org\.mpris\.MediaPlayer2\./, "");
    }

    readonly property string trackTitle: root.active ? (Media.title.length > 0 ? Media.title : "Unknown track") : "No media playing"
    readonly property string trackArtist: root.active ? (Media.artist.length > 0 ? Media.artist : "Unknown artist") : "Start playback in any MPRIS player"
    readonly property string trackAlbum: root.active ? Media.album : ""

    // Firefox/YouTube often omits mpris:artUrl; derive the public thumbnail
    // from the track URL instead of leaving the cover blank.
    readonly property string artSource: {
        if (Media.artUrl.length > 0)
            return Media.artUrl;

        var url = String(Media.trackUrl || "");
        var match = url.match(/[?&]v=([A-Za-z0-9_-]{11})/);
        if (!match)
            match = url.match(/youtu\.be\/([A-Za-z0-9_-]{11})/);
        return match ? "https://i.ytimg.com/vi/" + match[1] + "/mqdefault.jpg" : "";
    }

    property real curPos: 0
    property real curLen: 0
    property real lastTickAt: 0
    property real settleDeadline: 0

    readonly property real shownPos: root.curLen > 0 ? Math.min(root.curPos, root.curLen) : root.curPos
    readonly property real progress: root.curLen > 0 ? Math.max(0, Math.min(1, root.shownPos / root.curLen)) : 0

    implicitWidth: 732
    implicitHeight: 339

    function fmtTime(seconds) {
        var s = Math.max(0, Math.floor(Number(seconds) || 0));
        var m = Math.floor(s / 60);
        var sec = s % 60;
        return m + ":" + (sec < 10 ? "0" + sec : String(sec));
    }

    // Firefox/YouTube transiently drops mpris:length while seeking or
    // updating metadata. Quickshell then falls back to returning position as
    // length, which would make the progress bar jump to 100%. Keep the last
    // valid duration for the current track instead.
    function syncLength() {
        if (!root.player || root.player.lengthSupported === false)
            return;

        var len = Number(root.player.length) || 0;
        if (!isFinite(len) || len <= 0)
            return;

        if (root.curLen <= 0 || len > root.curLen + 0.5)
            root.curLen = len;
    }

    function resetTrackProgress() {
        // After a track change some players briefly keep reporting the old
        // position. Hide that stale value with a short, bounded local clock.
        var now = Date.now();
        root.curPos = 0;
        root.curLen = 0;
        root.lastTickAt = now;
        root.settleDeadline = root.playing ? now + 1200 : 0;
        root.syncLength();
    }

    function seekTo(fraction) {
        if (!root.player || !root.player.canSeek || root.player.positionSupported === false)
            return;

        root.syncLength();
        if (root.curLen <= 0)
            return;

        var f = Number(fraction) || 0;
        var target = Math.max(0, Math.min(1, f)) * root.curLen;
        root.settleDeadline = 0;
        root.curPos = target;
        root.lastTickAt = Date.now();
        root.player.position = target;
    }

    function syncPosition() {
        if (!root.player)
            return;

        var now = Date.now();
        var elapsed = root.lastTickAt > 0 ? Math.max(0, Math.min((now - root.lastTickAt) / 1000, 1.0)) : 0;
        root.lastTickAt = now;
        root.syncLength();

        var cap = root.curLen > 0 ? root.curLen : 1e12;
        var supported = root.player.positionSupported !== false;

        if (!supported) {
            if (root.playing)
                root.curPos = Math.min(cap, root.curPos + elapsed);
            return;
        }

        var p = Math.max(0, Number(root.player.position) || 0);

        if (root.settleDeadline > 0) {
            if (now < root.settleDeadline) {
                var expected = root.curPos + (root.playing ? elapsed : 0);
                if (Math.abs(p - expected) <= 1.0) {
                    root.settleDeadline = 0;
                } else {
                    root.curPos = Math.min(cap, expected);
                    return;
                }
            } else {
                // Never let track-change settling lock the bar out of sync.
                root.settleDeadline = 0;
            }
        }

        root.curPos = root.curLen > 0 ? Math.min(p, root.curLen) : p;
        console.log("MediaSync p=" + p + " len=" + root.curLen + " pos=" + root.curPos + " settle=" + root.settleDeadline + " now=" + now);
    }

    // Quickshell already extrapolates MPRIS position from its last timestamp,
    // so read it periodically and use it directly as the source of truth.
    Timer {
        interval: 250
        repeat: true
        running: root.visible && root.active
        triggeredOnStart: true

        onTriggered: root.syncPosition()
    }

    Connections {
        target: Media

        function onTrackKeyChanged() {
            root.resetTrackProgress();
        }

        function onPlayingChanged() {
            root.lastTickAt = Date.now();
            if (root.visible && root.active)
                root.syncPosition();
        }

        function onActiveChanged() {
            root.settleDeadline = 0;
            root.lastTickAt = Date.now();
            if (!root.active) {
                root.curPos = 0;
                root.curLen = 0;
            } else if (root.visible) {
                root.syncPosition();
            }
        }
    }

    Row {
        id: layout

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 196
        spacing: 18

        // ── cover art ───────────────────────────────────────────────────
        Rectangle {
            id: cover

            width: 196
            height: 196
            radius: 10
            anchors.verticalCenter: parent.verticalCenter
            color: Qt.alpha(Theme.surface, .5)
            border.width: 1
            border.color: root.playing ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.5) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
            clip: true

            Behavior on border.color {
                ColorAnimation {
                    duration: Theme.durHover
                }
            }

            Image {
                id: artwork

                anchors.fill: parent
                source: root.artSource
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
                visible: status === Image.Ready
            }

            IconText {
                anchors.centerIn: parent
                visible: artwork.status !== Image.Ready
                text: "music_note"
                font.pixelSize: 52
                fill: 0
                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.45)
            }

            // Playback state, over the artwork.
            Rectangle {
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                anchors.margins: 10
                visible: root.active
                width: stateRow.implicitWidth + 14
                height: 20
                radius: 5
                color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.78)
                border.width: 1
                border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)

                Row {
                    id: stateRow

                    anchors.centerIn: parent
                    spacing: 5

                    IconText {
                        text: root.playing ? "graphic_eq" : "pause"
                        font.pixelSize: 12
                        fill: 0
                        color: Theme.accent
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.playing ? "PLAYING" : "PAUSED"
                        color: Theme.accent
                        font.family: Theme.mono
                        font.pixelSize: 9
                        font.letterSpacing: 1
                        renderType: Text.NativeRendering
                    }
                }
            }
        }

        // ── track, progress and transport ──────────────────────────────
        Column {
            width: root.width - cover.width - layout.spacing
            anchors.verticalCenter: parent.verticalCenter
            spacing: 9

            Item {
                width: parent.width
                height: 18

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "NOW PLAYING"
                    color: Theme.subtext
                    font.family: Theme.mono
                    font.pixelSize: 10
                    font.letterSpacing: 1
                    renderType: Text.NativeRendering
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    visible: root.active

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.playerName
                        color: Theme.subtext
                        font.family: Theme.mono
                        font.pixelSize: 10
                        font.letterSpacing: 0.6
                        renderType: Text.NativeRendering
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
            }

            Column {
                width: parent.width
                spacing: 3

                Text {
                    width: parent.width
                    text: root.trackTitle
                    color: Theme.text
                    font.family: Theme.mono
                    font.pixelSize: 18
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                    renderType: Text.NativeRendering
                }

                Text {
                    width: parent.width
                    text: root.trackArtist
                    color: Theme.subtext
                    font.family: Theme.mono
                    font.pixelSize: 12
                    elide: Text.ElideRight
                    renderType: Text.NativeRendering
                }

                Text {
                    width: parent.width
                    visible: root.trackAlbum.length > 0
                    text: root.trackAlbum
                    color: Qt.rgba(Theme.subtext.r, Theme.subtext.g, Theme.subtext.b, 0.75)
                    font.family: Theme.mono
                    font.pixelSize: 11
                    elide: Text.ElideRight
                    renderType: Text.NativeRendering
                }

                Text {
                    width: parent.width
                    visible: !root.active
                    text: "MPD · Spotify · Firefox · any MPRIS player"
                    color: Qt.rgba(Theme.subtext.r, Theme.subtext.g, Theme.subtext.b, 0.65)
                    font.family: Theme.mono
                    font.pixelSize: 10
                    elide: Text.ElideRight
                    renderType: Text.NativeRendering
                }
            }

            Item {
                width: parent.width
                height: 34
                visible: root.active

                Rectangle {
                    id: seekTrack

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.topMargin: 4
                    height: 4
                    radius: 2
                    color: Qt.rgba(Theme.subtext.r, Theme.subtext.g, Theme.subtext.b, 0.22)

                    Rectangle {
                        width: seekTrack.width * root.progress
                        height: parent.height
                        radius: parent.radius
                        color: Theme.accent

                        Behavior on width {
                            NumberAnimation {
                                duration: seekArea.pressed ? 0 : 250
                                easing.type: Easing.OutCubic
                            }
                        }
                    }

                    Rectangle {
                        x: seekTrack.width * root.progress - width / 2
                        anchors.verticalCenter: parent.verticalCenter
                        width: seekArea.containsMouse || seekArea.pressed ? 10 : 0
                        height: width
                        radius: width / 2
                        color: Theme.accent
                        visible: root.curLen > 0

                        Behavior on width {
                            NumberAnimation {
                                duration: 120
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                }

                MouseArea {
                    id: seekArea

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    height: 14
                    hoverEnabled: true
                    enabled: root.player ? root.player.canSeek : false
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onPressed: function (mouse) {
                        root.seekTo(mouse.x / width);
                    }
                    onPositionChanged: function (mouse) {
                        if (pressed)
                            root.seekTo(mouse.x / width);
                    }
                }

                Text {
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    text: root.fmtTime(root.shownPos)
                    color: Theme.subtext
                    font.family: Theme.mono
                    font.pixelSize: 10
                    renderType: Text.NativeRendering
                }

                Text {
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    text: root.curLen > 0 ? root.fmtTime(root.curLen) : "LIVE"
                    color: Theme.subtext
                    font.family: Theme.mono
                    font.pixelSize: 10
                    renderType: Text.NativeRendering
                }
            }

            Item {
                width: parent.width
                height: 42
                visible: root.active

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 8

                    Rectangle {
                        id: shuffleButton

                        readonly property bool usable: Media.shuffleSupported
                        readonly property bool on: Media.shuffleEnabled

                        anchors.verticalCenter: parent.verticalCenter
                        width: 34
                        height: 34
                        radius: 8
                        color: !shuffleButton.usable ? Qt.alpha(Theme.surface, .5) : (shuffleArea.containsMouse ? Qt.alpha(Theme.surfaceHigh, .5) : (shuffleButton.on ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16) : Qt.alpha(Theme.surface, .5)))
                        border.width: 1
                        border.color: !shuffleButton.usable ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.10) : (shuffleArea.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.6) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, shuffleButton.on ? 0.5 : 0.16))

                        Behavior on color {
                            ColorAnimation {
                                duration: Theme.durHover
                            }
                        }

                        IconText {
                            anchors.centerIn: parent
                            text: "shuffle"
                            font.pixelSize: 16
                            fill: shuffleButton.on ? 1 : 0
                            color: !shuffleButton.usable ? Qt.rgba(Theme.subtext.r, Theme.subtext.g, Theme.subtext.b, 0.35) : (shuffleButton.on ? Theme.accent : Theme.text)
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

                        readonly property bool usable: root.player ? root.player.canGoPrevious : false

                        anchors.verticalCenter: parent.verticalCenter
                        width: 34
                        height: 34
                        radius: 8
                        color: !prevButton.usable ? Qt.alpha(Theme.surface, .5) : (prevArea.containsMouse ? Qt.alpha(Theme.surfaceHigh, .5) : Qt.alpha(Theme.surface, .5))
                        border.width: 1
                        border.color: !prevButton.usable ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.10) : (prevArea.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.6) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16))

                        Behavior on color {
                            ColorAnimation {
                                duration: Theme.durHover
                            }
                        }

                        IconText {
                            anchors.centerIn: parent
                            text: "skip_previous"
                            font.pixelSize: 17
                            fill: 0
                            color: prevButton.usable ? Theme.text : Qt.rgba(Theme.subtext.r, Theme.subtext.g, Theme.subtext.b, 0.35)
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

                        readonly property bool usable: root.player ? root.player.canTogglePlaying : false

                        width: 42
                        height: 42
                        radius: 8
                        color: !playButton.usable ? Qt.alpha(Theme.surface, .5) : (playArea.containsMouse ? Qt.alpha(Theme.surfaceHigh, 0.5) : Qt.alpha(Theme.accent, 0.16))
                        border.width: 1
                        border.color: !playButton.usable ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.10) : (playArea.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.6) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.45))

                        Behavior on color {
                            ColorAnimation {
                                duration: Theme.durHover
                            }
                        }

                        IconText {
                            anchors.centerIn: parent
                            text: root.playing ? "pause" : "play_arrow"
                            font.pixelSize: 22
                            fill: 0
                            color: playButton.usable ? Theme.accent : Qt.rgba(Theme.subtext.r, Theme.subtext.g, Theme.subtext.b, 0.35)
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

                        readonly property bool usable: root.player ? root.player.canGoNext : false

                        anchors.verticalCenter: parent.verticalCenter
                        width: 34
                        height: 34
                        radius: 8
                        color: !nextButton.usable ? Qt.alpha(Theme.surface, .5) : (nextArea.containsMouse ? Qt.alpha(Theme.surfaceHigh, .5) : Qt.alpha(Theme.surface, .5))
                        border.width: 1
                        border.color: !nextButton.usable ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.10) : (nextArea.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.6) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16))

                        Behavior on color {
                            ColorAnimation {
                                duration: Theme.durHover
                            }
                        }

                        IconText {
                            anchors.centerIn: parent
                            text: "skip_next"
                            font.pixelSize: 17
                            fill: 0
                            color: nextButton.usable ? Theme.text : Qt.rgba(Theme.subtext.r, Theme.subtext.g, Theme.subtext.b, 0.35)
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
                        width: 34
                        height: 34
                        radius: 8
                        color: !loopButton.usable ? Qt.alpha(Theme.surface, .5) : (loopArea.containsMouse ? Qt.alpha(Theme.surfaceHigh, .5) : (loopButton.on ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16) : Qt.alpha(Theme.surface, .5)))
                        border.width: 1
                        border.color: !loopButton.usable ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.10) : (loopArea.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.6) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, loopButton.on ? 0.5 : 0.16))

                        Behavior on color {
                            ColorAnimation {
                                duration: Theme.durHover
                            }
                        }

                        IconText {
                            anchors.centerIn: parent
                            text: loopButton.mode === "track" ? "repeat_one" : "repeat"
                            font.pixelSize: 16
                            fill: loopButton.on ? 1 : 0
                            color: !loopButton.usable ? Qt.rgba(Theme.subtext.r, Theme.subtext.g, Theme.subtext.b, 0.35) : (loopButton.on ? Theme.accent : Theme.text)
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
    }

    Rectangle {
        id: spectrumDivider

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: layout.bottom
        anchors.topMargin: 12
        height: 1
        color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
    }

    Column {
        id: spectrumSection

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: spectrumDivider.bottom
        anchors.topMargin: 10
        spacing: 6

        Item {
            width: parent.width
            height: 18

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "SPECTRUM"
                color: Theme.subtext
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
                    color: root.playing ? Theme.accent : Qt.rgba(Theme.subtext.r, Theme.subtext.g, Theme.subtext.b, 0.45)

                    Behavior on color {
                        ColorAnimation {
                            duration: Theme.durHover
                        }
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.playing ? "CAVA · LIVE" : "CAVA · IDLE"
                    color: root.playing ? Theme.accent : Theme.subtext
                    font.family: Theme.mono
                    font.pixelSize: 10
                    font.letterSpacing: 1
                    renderType: Text.NativeRendering
                }
            }
        }

        CavaSpectrum {
            id: spectrum

            width: parent.width
            height: 96
            bands: 28
            framerate: 30
            active: root.visible
            playing: root.playing
        }
    }
}
