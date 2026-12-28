pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "lyrics/LyricsMatcher.js" as Matcher

// Track lyrics lookup for the Now Playing window.
// Order: local .lrc/.txt sidecar -> LRCLIB exact -> LRCLIB search ->
// lyrics.ovh (plain fallback). Runs only while the window asks for it and
// keeps a tiny in-memory cache keyed by the current track.
Singleton {
    id: root

    property bool enabled: false

    // idle | loading | ready | notfound | error
    property string state: "idle"
    property string loadedKey: ""
    property string source: ""
    property bool synced: false
    property bool instrumental: false
    property var lines: []
    property var plainLines: []
    property string message: ""

    property var cache: ({})
    property var cacheOrder: []
    property int lookupGen: 0
    property var queryTrack: ({})
    property bool hadResponse: false

    readonly property string requestKey: {
        if (!Media.active)
            return "";
        var base = String(Media.trackKey || "");
        if (base.length === 0)
            base = "title:" + Media.title;
        // Append the visible metadata too: MPRIS players sometimes publish
        // title/album before artist, and a URL-only key would not re-trigger
        // the lookup once the artist finally arrives.
        return base + "\n" + Media.title + "\n" + Media.artist + "\n" + Media.album;
    }

    readonly property int lineCount: {
        if (root.synced)
            return root.lines ? root.lines.length : 0;
        return root.plainLines ? root.plainLines.length : 0;
    }

    readonly property string sourceLabel: {
        if (root.source.length === 0)
            return "";
        if (root.instrumental)
            return root.source + " · INSTRUMENTAL";
        return root.source + (root.synced ? " · SYNCED" : " · PLAIN");
    }

    function currentTrack() {
        var duration = 0;
        if (Media.player && Media.player.lengthSupported !== false) {
            var len = Number(Media.player.length) || 0;
            if (isFinite(len) && len > 0)
                duration = len;
        }
        var playerInfo = Media.player ? ((Media.player.dbusName || "") + " " + (Media.player.identity || "")).toLowerCase() : "";
        return {
            title: String(Media.title || ""),
            artist: String(Media.artist || ""),
            album: String(Media.album || ""),
            duration: duration,
            url: String(Media.trackUrl || ""),
            mpd: /\bmpd\b|mpd-mpris|mpdris/.test(playerInfo)
        };
    }

    function filePathFromUrl(url) {
        var value = String(url || "").trim();
        if (value.length === 0)
            return "";
        var path = "";
        if (value.indexOf("file://") === 0) {
            path = value.substring(7);
            if (path.indexOf("localhost/") === 0)
                path = path.substring(9);
            if (path.charAt(0) !== "/" && path.charAt(1) === "/")
                path = path.substring(2);
        } else if (value.charAt(0) === "/") {
            path = value;
        } else {
            return "";
        }
        try {
            path = decodeURIComponent(path);
        } catch (e) {}
        return path;
    }

    function cancelProcs() {
        if (sidecarProc.running)
            sidecarProc.running = false;
        if (mpdPathProc.running)
            mpdPathProc.running = false;
        if (lrclibGetProc.running)
            lrclibGetProc.running = false;
        if (lrclibSearchProc.running)
            lrclibSearchProc.running = false;
        if (ovhProc.running)
            ovhProc.running = false;
    }

    function cacheGet(key) {
        if (!key || !root.cache[key])
            return null;
        return root.cache[key];
    }

    function cachePut(key, entry) {
        if (!key)
            return;
        var next = {};
        var old = root.cache;
        for (var k in old)
            next[k] = old[k];
        next[key] = entry;

        var order = [];
        for (var i = 0; i < root.cacheOrder.length; ++i) {
            if (root.cacheOrder[i] !== key)
                order.push(root.cacheOrder[i]);
        }
        order.push(key);
        while (order.length > 24) {
            var drop = order.shift();
            delete next[drop];
        }
        root.cache = next;
        root.cacheOrder = order;
    }

    function cacheDrop(key) {
        if (!key || !root.cache[key])
            return;
        var next = {};
        for (var k in root.cache) {
            if (k !== key)
                next[k] = root.cache[k];
        }
        root.cache = next;
    }

    function resetDisplay() {
        root.synced = false;
        root.instrumental = false;
        root.source = "";
        root.lines = [];
        root.plainLines = [];
        root.message = "";
    }

    function applyEntry(entry, fromCache) {
        root.synced = entry.synced === true;
        root.instrumental = entry.instrumental === true;
        root.source = String(entry.source || "");
        root.lines = entry.lines || [];
        root.plainLines = entry.plainLines || [];
        root.message = "";
        root.state = "ready";
        if (!fromCache && root.loadedKey.length > 0)
            root.cachePut(root.loadedKey, entry);
    }

    function reload(force) {
        root.lookupGen += 1;
        root.cancelProcs();
        root.hadResponse = false;
        root.queryTrack = ({});

        if (!root.enabled) {
            root.state = "idle";
            return;
        }

        var key = root.requestKey;
        if (!Media.active || key.length === 0) {
            root.loadedKey = "";
            root.resetDisplay();
            root.state = "idle";
            return;
        }

        root.loadedKey = key;
        if (force)
            root.cacheDrop(key);
        var cached = force ? null : root.cacheGet(key);
        if (cached) {
            root.applyEntry(cached, true);
            return;
        }

        root.resetDisplay();
        root.state = "loading";
        root.queryTrack = root.currentTrack();
        root.startSidecar();
    }

    function retry() {
        if (!Media.active)
            return;
        root.reload(true);
    }

    function cancel() {
        root.lookupGen += 1;
        root.cancelProcs();
        root.queryTrack = ({});
        root.resetDisplay();
        root.state = "idle";
    }

    onEnabledChanged: {
        if (root.enabled)
            root.reload(false);
        else
            root.cancel();
    }

    onRequestKeyChanged: {
        if (root.enabled)
            root.reload(false);
    }

    // ── Local sidecar ───────────────────────────────────────────────────
    readonly property string sidecarScript: [
        'p="$1"',
        '[ -n "$p" ] || exit 1',
        'dir=$(dirname -- "$p")',
        'base=$(basename -- "$p")',
        'stem="${base%.*}"',
        'for cand in "$dir/$stem.lrc" "$dir/$stem.LRC" "$p.lrc" "$dir/$stem.txt" "$dir/lyrics/$stem.lrc"; do',
        '  if [ -f "$cand" ]; then cat -- "$cand"; exit 0; fi',
        'done',
        'exit 1'
    ].join("\n")

    // mpd-mpris does not expose xesam:url, so ask MPD for the current
    // relative track path and resolve it against music_directory.
    readonly property string mpdPathScript: [
        'command -v mpc >/dev/null 2>&1 || exit 1',
        'file=$(mpc --format "%file%" current 2>/dev/null | head -n 1)',
        '[ -n "$file" ] || exit 1',
        'case "$file" in /*) printf "%s" "$file"; exit 0;; esac',
        'conf="${XDG_CONFIG_HOME:-$HOME/.config}/mpd/mpd.conf"',
        'dir=""',
        'if [ -f "$conf" ]; then',
        '  dir=$(awk -F\'"\' \'/^[[:space:]]*music_directory[[:space:]]/ {print $2; exit}\' "$conf" 2>/dev/null)',
        'fi',
        '[ -n "$dir" ] || dir="$HOME/Music"',
        'case "$dir" in "~") dir="$HOME" ;; "~/"*) dir="$HOME/${dir:2}" ;; esac',
        'printf "%s/%s" "${dir%/}" "$file"'
    ].join("\n")

    function startSidecarForPath(localPath) {
        if (String(localPath || "").length === 0) {
            root.startLrclibGet();
            return;
        }
        sidecarProc.startedGen = root.lookupGen;
        sidecarProc.command = ["bash", "-c", root.sidecarScript, "nshell-lyrics", localPath];
        sidecarProc.running = true;
    }

    function startSidecar() {
        var localPath = root.filePathFromUrl(root.queryTrack.url);
        if (localPath.length > 0) {
            root.startSidecarForPath(localPath);
            return;
        }
        if (root.queryTrack.mpd === true) {
            mpdPathProc.startedGen = root.lookupGen;
            mpdPathProc.command = ["bash", "-c", root.mpdPathScript];
            mpdPathProc.running = true;
            return;
        }
        root.startLrclibGet();
    }

    function parseLrc(raw) {
        var text = String(raw || "").replace(/\r\n?/g, "\n");
        var rawLines = text.split("\n");
        var offsetMs = 0;
        var i;

        for (i = 0; i < rawLines.length; ++i) {
            var om = rawLines[i].match(/^\s*\[offset:\s*([+-]?\d+)\s*\]\s*$/i);
            if (om) {
                offsetMs = parseInt(om[1], 10) || 0;
                break;
            }
        }

        var timed = [];
        var plain = [];
        var metaRe = /^\s*\[(ar|ti|al|by|re|ve|length|tool|offset|language|la|id|au):[^\]]*\]\s*$/i;
        var stampRe = /^\s*\[(\d{1,3}):(\d{1,2})(?:[.:](\d{1,3}))?\]/;

        for (i = 0; i < rawLines.length; ++i) {
            var line = rawLines[i];
            if (line.trim().length === 0)
                continue;
            if (metaRe.test(line))
                continue;

            var stamps = [];
            var rest = line;
            var match = rest.match(stampRe);
            while (match) {
                var minutes = parseInt(match[1], 10) || 0;
                var seconds = parseInt(match[2], 10) || 0;
                var fracRaw = match[3] || "";
                var frac = 0;
                if (fracRaw.length === 1)
                    frac = parseInt(fracRaw, 10) / 10;
                else if (fracRaw.length === 2)
                    frac = parseInt(fracRaw, 10) / 100;
                else if (fracRaw.length === 3)
                    frac = parseInt(fracRaw, 10) / 1000;
                stamps.push(minutes * 60 + seconds + frac + offsetMs / 1000);
                rest = rest.substring(match[0].length);
                match = rest.match(stampRe);
            }

            // Strip enhanced word-sync tags <mm:ss.xx> while keeping text.
            var content = rest.replace(/<\d{1,3}:\d{1,2}(?:[.:]\d{1,3})?>/g, "").trim();

            if (stamps.length === 0) {
                var plainContent = line.replace(/<\d{1,3}:\d{1,2}(?:[.:]\d{1,3})?>/g, "").trim();
                if (plainContent.length > 0)
                    plain.push(plainContent);
                continue;
            }
            for (var s = 0; s < stamps.length; ++s)
                timed.push({ time: Math.max(0, stamps[s]), text: content });
        }

        if (timed.length > 0) {
            timed.sort(function (a, b) {
                return a.time - b.time;
            });
            var merged = [];
            for (i = 0; i < timed.length; ++i) {
                var item = timed[i];
                if (merged.length > 0 && Math.abs(merged[merged.length - 1].time - item.time) < 0.01) {
                    if (item.text.length > 0)
                        merged[merged.length - 1].text = item.text;
                } else {
                    merged.push(item);
                }
            }
            return { synced: true, lines: merged, plain: merged.map(function (x) { return x.text; }) };
        }

        return { synced: false, lines: [], plain: plain };
    }

    function isInstrumentalText(raw) {
        var normalized = String(raw || "").trim().toLowerCase();
        return /^\[?(instrumental|instrumental version|no lyrics|music only)\]?$/i.test(normalized);
    }

    function finishReady(source, raw, instrumental) {
        if (instrumental === true) {
            root.applyEntry({
                synced: false,
                instrumental: true,
                source: source,
                lines: [],
                plainLines: []
            }, false);
            return;
        }

        var rawText = String(raw || "").replace(/\r\n?/g, "\n");
        if (isInstrumentalText(rawText)) {
            root.finishReady(source, "", true);
            return;
        }

        var parsed = root.parseLrc(rawText);
        if (parsed.synced && parsed.lines.length > 0) {
            root.applyEntry({
                synced: true,
                instrumental: false,
                source: source,
                lines: parsed.lines,
                plainLines: parsed.plain
            }, false);
            return;
        }

        var plain = parsed.plain;
        var filtered = [];
        for (var i = 0; i < plain.length; ++i) {
            var l = String(plain[i] || "").trim();
            if (l.length > 0)
                filtered.push(l);
        }
        if (filtered.length === 0) {
            root.finishError();
            return;
        }
        root.applyEntry({
            synced: false,
            instrumental: false,
            source: source,
            lines: [],
            plainLines: filtered
        }, false);
    }

    function finishNotFound() {
        if (root.loadedKey === "" || root.state === "ready")
            return;
        root.resetDisplay();
        root.state = root.hadResponse ? "notfound" : "error";
        root.message = root.hadResponse ? "" : "Could not reach the lyrics service";
    }

    function finishError() {
        if (root.state === "ready")
            return;
        root.resetDisplay();
        root.state = "error";
        root.message = "Could not load lyrics";
    }

    function parseJson(text) {
        var trimmed = String(text || "").trim();
        if (trimmed.length === 0)
            return null;
        try {
            return JSON.parse(trimmed);
        } catch (e) {
            return null;
        }
    }

    function hasLyricsPayload(obj) {
        if (!obj || typeof obj !== "object")
            return false;
        if (obj.instrumental === true)
            return true;
        return String(obj.syncedLyrics || "").trim().length > 0
                || String(obj.plainLyrics || "").trim().length > 0;
    }

    // ── LRCLIB exact ────────────────────────────────────────────────────
    function startLrclibGet() {
        var track = root.queryTrack;
        var args = [
            "curl", "-sS", "-f", "-m", "8",
            "-A", "nshell/1.0 (desktop lyrics client)",
            "-G", "https://lrclib.net/api/get"
        ];
        args.push("--data-urlencode", "track_name=" + track.title);
        args.push("--data-urlencode", "artist_name=" + track.artist);
        if (track.album.length > 0)
            args.push("--data-urlencode", "album_name=" + track.album);
        if (track.duration > 0)
            args.push("--data-urlencode", "duration=" + String(Math.round(track.duration)));

        lrclibGetProc.startedGen = root.lookupGen;
        lrclibGetProc.command = args;
        lrclibGetProc.running = true;
    }

    function onLrclibGetExit(code) {
        if (code === 0) {
            var obj = root.parseJson(lrclibGetOut.text);
            if (obj && root.hasLyricsPayload(obj)) {
                root.hadResponse = true;
                if (obj.instrumental === true)
                    root.finishReady("LRCLIB", "", true);
                else if (String(obj.syncedLyrics || "").trim().length > 0)
                    root.finishReady("LRCLIB", obj.syncedLyrics, false);
                else
                    root.finishReady("LRCLIB", obj.plainLyrics, false);
                return;
            }
        }
        root.startLrclibSearch();
    }

    // ── LRCLIB search ───────────────────────────────────────────────────
    function startLrclibSearch() {
        var track = root.queryTrack;
        var plan = Matcher.queryPlan(track);
        var title = plan.cleanTitle || track.title;
        var artist = plan.mainArtist || track.artist;
        var args = [
            "curl", "-sS", "-f", "-m", "8",
            "-A", "nshell/1.0 (desktop lyrics client)",
            "-G", "https://lrclib.net/api/search"
        ];
        if (title.length > 0)
            args.push("--data-urlencode", "track_name=" + title);
        if (artist.length > 0)
            args.push("--data-urlencode", "artist_name=" + artist);

        lrclibSearchProc.startedGen = root.lookupGen;
        lrclibSearchProc.command = args;
        lrclibSearchProc.running = true;
    }

    function mapCandidate(c) {
        return {
            title: String(c.trackName || c.name || ""),
            artist: String(c.artistName || ""),
            album: String(c.albumName || ""),
            duration: Number(c.duration) || 0,
            instrumental: c.instrumental === true,
            syncedLyrics: String(c.syncedLyrics || ""),
            plainLyrics: String(c.plainLyrics || ""),
            quality: String(c.syncedLyrics || "").length > 0 ? "synced" : "plain"
        };
    }

    function pickFallbackCandidate(candidates) {
        var best = null;
        var bestScore = -1;
        for (var i = 0; i < candidates.length; ++i) {
            var c = candidates[i];
            if (!c || (!c.instrumental
                    && String(c.syncedLyrics || "").length === 0
                    && String(c.plainLyrics || "").length === 0))
                continue;
            var score = 0;
            if (String(c.syncedLyrics || "").length > 0)
                score += 2;
            if (c.instrumental === true)
                score += 1;
            if (c.title && root.queryTrack.title) {
                var sim = Matcher.titleScore(root.queryTrack.title, c.title);
                score += sim * 1.5;
            }
            if (root.queryTrack.duration > 0 && Number(c.duration) > 0) {
                var diff = Math.abs(root.queryTrack.duration - Number(c.duration));
                if (diff <= 2)
                    score += 1.2;
                else if (diff <= 6)
                    score += 0.5;
                else if (diff > 25)
                    score -= 0.8;
            }
            if (score > bestScore) {
                bestScore = score;
                best = c;
            }
        }
        return best;
    }

    function onLrclibSearchExit(code) {
        if (code === 0) {
            var data = root.parseJson(lrclibSearchOut.text);
            if (data && Object.prototype.toString.call(data) === "[object Array]") {
                root.hadResponse = true;
                var mapped = [];
                for (var i = 0; i < data.length; ++i)
                    mapped.push(root.mapCandidate(data[i]));

                var track = root.queryTrack;
                var chosen = Matcher.selectBest(track, mapped);
                if (!chosen)
                    chosen = root.pickFallbackCandidate(mapped);

                if (chosen) {
                    if (chosen.instrumental === true)
                        root.finishReady("LRCLIB", "", true);
                    else if (String(chosen.syncedLyrics || "").trim().length > 0)
                        root.finishReady("LRCLIB", chosen.syncedLyrics, false);
                    else
                        root.finishReady("LRCLIB", chosen.plainLyrics, false);
                    return;
                }
            }
        }
        root.startLyricsOvh();
    }

    // ── lyrics.ovh fallback (plain) ─────────────────────────────────────
    function startLyricsOvh() {
        var track = root.queryTrack;
        var plan = Matcher.queryPlan(track);
        var title = plan.cleanTitle || track.title;
        var artist = plan.mainArtist || track.artist;
        if (title.length === 0 || artist.length === 0) {
            root.finishNotFound();
            return;
        }
        var url = "https://api.lyrics.ovh/v1/" + encodeURIComponent(artist) + "/" + encodeURIComponent(title);
        ovhProc.startedGen = root.lookupGen;
        ovhProc.command = [
            "curl", "-sS", "-f", "-m", "8",
            "-A", "nshell/1.0 (desktop lyrics client)",
            url
        ];
        ovhProc.running = true;
    }

    function onOvhExit(code) {
        if (code === 0) {
            var obj = root.parseJson(ovhOut.text);
            if (obj && typeof obj.lyrics === "string") {
                root.hadResponse = true;
                var raw = obj.lyrics;
                if (raw.trim().length > 0) {
                    root.finishReady("LYRICS.OVH", raw, false);
                    return;
                }
            }
        }
        root.finishNotFound();
    }

    Process {
        id: mpdPathProc
        property int startedGen: -1
        command: []
        running: false

        stdout: StdioCollector {
            id: mpdPathOut
            waitForEnd: true
        }

        stderr: StdioCollector {
            id: mpdPathErr
            waitForEnd: true
        }

        onExited: function (exitCode, exitStatus) {
            if (startedGen !== root.lookupGen)
                return;
            var p = exitCode === 0 ? String(mpdPathOut.text || "").trim() : "";
            if (p.length > 0 && p.indexOf("\n") < 0)
                root.startSidecarForPath(p);
            else
                root.startLrclibGet();
        }
    }

    Process {
        id: sidecarProc
        property int startedGen: -1
        command: []
        running: false

        stdout: StdioCollector {
            id: sidecarOut
            waitForEnd: true
        }

        stderr: StdioCollector {
            id: sidecarErr
            waitForEnd: true
        }

        onExited: function (exitCode, exitStatus) {
            if (startedGen !== root.lookupGen)
                return;
            if (exitCode === 0 && String(sidecarOut.text || "").trim().length > 0) {
                root.hadResponse = true;
                root.finishReady("LOCAL .LRC", sidecarOut.text, false);
                return;
            }
            root.startLrclibGet();
        }
    }

    Process {
        id: lrclibGetProc
        property int startedGen: -1
        command: []
        running: false

        stdout: StdioCollector {
            id: lrclibGetOut
            waitForEnd: true
        }

        stderr: StdioCollector {
            id: lrclibGetErr
            waitForEnd: true
        }

        onExited: function (exitCode, exitStatus) {
            if (startedGen !== root.lookupGen)
                return;
            root.onLrclibGetExit(exitCode);
        }
    }

    Process {
        id: lrclibSearchProc
        property int startedGen: -1
        command: []
        running: false

        stdout: StdioCollector {
            id: lrclibSearchOut
            waitForEnd: true
        }

        stderr: StdioCollector {
            id: lrclibSearchErr
            waitForEnd: true
        }

        onExited: function (exitCode, exitStatus) {
            if (startedGen !== root.lookupGen)
                return;
            root.onLrclibSearchExit(exitCode);
        }
    }

    Process {
        id: ovhProc
        property int startedGen: -1
        command: []
        running: false

        stdout: StdioCollector {
            id: ovhOut
            waitForEnd: true
        }

        stderr: StdioCollector {
            id: ovhErr
            waitForEnd: true
        }

        onExited: function (exitCode, exitStatus) {
            if (startedGen !== root.lookupGen)
                return;
            root.onOvhExit(exitCode);
        }
    }
}
