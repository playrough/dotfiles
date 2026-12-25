pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Mpris

Singleton {
    id: root

    function isProxy(p) {
        var n = (p.dbusName || "") + " " + (p.identity || "");
        return /playerctld/i.test(n);
    }

    function isMpd(p) {
        var n = ((p.dbusName || "") + " " + (p.identity || "") + " " + (p.desktopEntry || "")).toLowerCase();
        return /\bmpd\b|mpd-mpris|mpdris|music player daemon/.test(n);
    }

    function isReal(p) {
        if (!p)
            return false;
        if (isProxy(p))
            return false;
        if (p.playbackState === MprisPlaybackState.Stopped)
            return false;

        return (p.trackTitle && p.trackTitle.length > 0) || p.playbackState === MprisPlaybackState.Playing;
    }

    readonly property var player: {
        var vals = Mpris.players ? Mpris.players.values : [];

        var mpdPlaying = null;
        var mpdPaused = null;
        var otherPlaying = null;
        var otherPaused = null;

        for (var i = 0; i < vals.length; i++) {
            var p = vals[i];
            if (!isReal(p))
                continue;

            var isPlaying = p.playbackState === MprisPlaybackState.Playing;
            var isPaused = p.playbackState === MprisPlaybackState.Paused;

            if (isMpd(p)) {
                if (isPlaying && mpdPlaying === null)
                    mpdPlaying = p;
                else if (isPaused && mpdPaused === null)
                    mpdPaused = p;
            } else {
                if (isPlaying && otherPlaying === null)
                    otherPlaying = p;
                else if (isPaused && otherPaused === null)
                    otherPaused = p;
            }
        }

        return mpdPlaying || otherPlaying || mpdPaused || otherPaused;
    }

    readonly property bool active: player !== null
    readonly property bool playing: player !== null && player.playbackState === MprisPlaybackState.Playing

    readonly property bool shuffleSupported: player !== null && player.shuffleSupported
    readonly property bool shuffleEnabled: player !== null && player.shuffle
    readonly property bool loopSupported: player !== null && player.loopSupported
    readonly property string loopMode: {
        if (!player)
            return "none";
        if (player.loopState === MprisLoopState.Track)
            return "track";
        if (player.loopState === MprisLoopState.Playlist)
            return "playlist";
        return "none";
    }
    readonly property bool loopEnabled: root.loopMode !== "none"

    readonly property string title: player ? String(player.trackTitle || "") : ""
    readonly property string artist: player ? String(player.trackArtist || "") : ""
    readonly property string album: player ? String(player.trackAlbum || "") : ""
    readonly property string artUrl: player ? String(player.trackArtUrl || "") : ""

    readonly property string trackUrl: {
        if (!root.player || !root.player.metadata)
            return "";

        var value = root.player.metadata["xesam:url"];
        if (value === undefined || value === null)
            return "";

        return String(value);
    }

    // Stable identity for the current track. Firefox emits several metadata
    // updates for the same video, so prefer the track URL when available.
    readonly property string trackKey: {
        if (!root.active || root.title.length === 0)
            return "";

        if (root.trackUrl.length > 0)
            return "url:" + root.trackUrl;

        return "title:" + root.title + "\n" + root.album;
    }

    property string lastTrackKey: ""
    property bool trackWatchReady: false

    signal trackChanged(string title, string artist)

    function armTrackWatch() {
        if (!root.trackWatchReady)
            return;

        trackDebounce.restart();
    }

    function commitTrackWatch() {
        if (!root.trackWatchReady)
            return;

        if (!root.player || root.player.playbackState !== MprisPlaybackState.Playing)
            return;

        if (root.title.length === 0 || root.trackKey.length === 0)
            return;

        if (root.trackKey === root.lastTrackKey)
            return;

        root.lastTrackKey = root.trackKey;
        root.trackChanged(root.title, root.artist);
    }

    onTrackKeyChanged: root.armTrackWatch()
    onTitleChanged: root.armTrackWatch()
    onArtistChanged: root.armTrackWatch()
    onPlayingChanged: root.armTrackWatch()

    Timer {
        id: startupTimer
        interval: 700
        repeat: false
        running: true

        onTriggered: {
            root.lastTrackKey = root.trackKey;
            root.trackWatchReady = true;
        }
    }

    Timer {
        id: trackDebounce
        interval: 400
        repeat: false

        onTriggered: root.commitTrackWatch()
    }

    readonly property string trackLabel: {
        if (title && artist)
            return title + " · " + artist;
        return title || artist;
    }

    readonly property string tooltipText: active ? (trackLabel || "No track") : "No media"

    function toggle() {
        if (player && player.canTogglePlaying)
            player.togglePlaying();
    }

    function next() {
        if (player && player.canGoNext)
            player.next();
    }

    function previous() {
        if (player && player.canGoPrevious)
            player.previous();
    }

    function toggleShuffle() {
        if (!player || !player.shuffleSupported)
            return;

        player.shuffle = !player.shuffle;
    }

    function cycleLoop() {
        if (!player || !player.loopSupported)
            return;

        if (player.loopState === MprisLoopState.None)
            player.loopState = MprisLoopState.Playlist;
        else if (player.loopState === MprisLoopState.Playlist)
            player.loopState = MprisLoopState.Track;
        else
            player.loopState = MprisLoopState.None;
    }
}
