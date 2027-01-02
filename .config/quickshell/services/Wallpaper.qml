pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Wallpaper library and apply pipeline.
// Scans the local wallpaper folders, remembers the active image from
// state/wallpaper, and runs scripts/theme.sh (matugen palette + awww random
// transition) while exposing progress/errors to the panel.
Singleton {
    id: root

    property var wallpapers: []
    property bool ready: false
    property bool scanning: false
    property int rev: 0

    property string currentPath: ""
    property int currentSourceIndex: -1
    property string currentScheme: "scheme-tonal-spot"
    property bool applying: false
    property string applyingPath: ""
    property int applyingSourceIndex: -1
    property string applyingScheme: ""
    property string queuedPath: ""
    property int queuedSourceIndex: -1
    property string queuedScheme: ""
    property bool syncing: false
    property bool syncQueued: false
    property string error: ""
    property var errorLines: []

    readonly property string defaultScheme: "scheme-tonal-spot"
    property string sortMode: "newest"
    readonly property string defaultSort: "newest"
    readonly property var sortChoices: [
        {
            value: "newest",
            label: "Newest first"
        },
        {
            value: "oldest",
            label: "Oldest first"
        },
        {
            value: "name-asc",
            label: "Name A\u2013Z"
        },
        {
            value: "name-desc",
            label: "Name Z\u2013A"
        },
        {
            value: "size-desc",
            label: "Largest first"
        },
        {
            value: "size-asc",
            label: "Smallest first"
        }
    ]
    readonly property var schemeTypes: [
        "scheme-tonal-spot",
        "scheme-vibrant",
        "scheme-content",
        "scheme-expressive",
        "scheme-fidelity",
        "scheme-fruit-salad",
        "scheme-monochrome",
        "scheme-neutral",
        "scheme-rainbow",
        "scheme-smart"
    ]

    // Source colors extracted by matugen for the wallpaper currently being
    // previewed in the panel. Results are cached per path.
    property var sourceColors: []
    property string sourceColorsPath: ""
    property bool sourceColorsLoading: false
    property int sourceColorsRev: 0
    property var sourceCache: ({})
    property string sourceProcPath: ""
    property string pendingSourcePath: ""
    property bool sourceStreamDone: false
    property bool sourceExited: false
    property int sourceExitCode: 0
    property var sourceParsed: []

    readonly property string statePath: Quickshell.shellPath("state/wallpaper")
    readonly property string sourceStatePath: Quickshell.shellPath("state/wallpaper-source")
    readonly property string schemeStatePath: Quickshell.shellPath("state/wallpaper-scheme")
    readonly property string scriptPath: Quickshell.shellPath("scripts/theme.sh")
    readonly property string wallpaperScriptPath: Quickshell.shellPath("scripts/awww-wallpaper.sh")
    readonly property string thumbDir: Quickshell.shellPath("state/thumbnails")

    readonly property string scanScript: [
        'THUMBS="' + root.thumbDir + '"',
        'mkdir -p "$THUMBS" 2>/dev/null || true',
        'for d in "$HOME/Downloads/wallpapers" "$HOME/Pictures/Wallpapers" "$HOME/Wallpapers" "$HOME/.local/share/wallpapers"; do',
        '  [ -d "$d" ] || continue',
        '  find "$d" -type f \\( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.webp" \\) -print0 2>/dev/null | while IFS= read -r -d "" f; do',
        '    s=$(stat -c %s "$f" 2>/dev/null || echo 0)',
        '    m=$(stat -c %Y "$f" 2>/dev/null || echo 0)',
        '    key=$(printf "%s|%s|%s" "$f" "$m" "$s" | md5sum | cut -d" " -f1)',
        '    thumb="$THUMBS/$key.jpg"',
        '    if [ ! -f "$thumb" ] && command -v magick >/dev/null 2>&1; then',
        '      tmp="$THUMBS/.$key.tmp.jpg"',
        '      rm -f "$tmp"',
        '      if magick "$f" -auto-orient -thumbnail "640x360^" -gravity center -extent 640x360 -strip -quality 82 "$tmp" >/dev/null 2>&1; then',
        '        mv -f "$tmp" "$thumb"',
        '      else',
        '        rm -f "$tmp"',
        '      fi',
        '    fi',
        '    if [ -f "$thumb" ]; then printf "%s\\t%s\\t%s\\t%s\\n" "$s" "$m" "$f" "$thumb"; else printf "%s\\t%s\\t%s\\t\\n" "$s" "$m" "$f"; fi',
        '  done',
        'done'
    ].join("\n")

    function fold(value) {
        var text = String(value || "").toLowerCase();
        try {
            if (text.normalize)
                text = text.normalize("NFD").replace(/[\u0300-\u036f]/g, "");
        } catch (e) {
        }
        return text.replace(/đ/g, "d");
    }

    function fileUrl(path) {
        var p = String(path || "");
        if (p.length === 0)
            return "";
        return "file://" + p.split("/").map(encodeURIComponent).join("/");
    }

    function mediaUrl(path) {
        var item = root.find(path);
        if (item && item.thumb && item.thumb.length > 0)
            return root.fileUrl(item.thumb);
        return root.fileUrl(path);
    }

    function baseName(path) {
        var p = String(path || "");
        if (p.length === 0)
            return "";
        var file = p.split("/").pop();
        var dot = file.lastIndexOf(".");
        var stem = dot > 0 ? file.slice(0, dot) : file;
        return stem.replace(/[_-]+/g, " ").replace(/\s+/g, " ").trim() || stem;
    }

    function formatSize(bytes) {
        var n = Number(bytes) || 0;
        if (n >= 1048576)
            return (n / 1048576).toFixed(1) + " MB";
        if (n >= 1024)
            return Math.round(n / 1024) + " KB";
        return n + " B";
    }

    function updateCurrent(text) {
        var p = String(text || "").trim();
        if (p.length > 0 && p !== root.currentPath) {
            root.currentPath = p;
            root.rev++;
            Qt.callLater(root.syncWallpaper);
        }
    }

    function expectedOutputs() {
        var screens = Quickshell.screens || [];
        var names = [];
        for (var i = 0; i < screens.length; i++) {
            if (screens[i] && screens[i].name)
                names.push(screens[i].name);
        }
        return names.join(",");
    }

    function syncWallpaper() {
        if (root.currentPath.length === 0)
            return;
        if (root.applying) {
            root.syncQueued = true;
            return;
        }
        if (syncProc.running) {
            root.syncQueued = true;
            return;
        }
        root.syncQueued = false;
        root.syncing = true;
        syncProc.command = [
            "env",
            "NSHELL_EXPECTED_OUTPUTS=" + root.expectedOutputs(),
            "bash",
            root.wallpaperScriptPath,
            root.currentPath,
            "--transition-type",
            "none"
        ];
        syncProc.running = true;
    }

    function updateCurrentSource(text) {
        var raw = String(text || "").trim();
        var idx = -1;
        if (/^[0-9]+$/.test(raw))
            idx = Number(raw);
        if (idx >= 0 && idx <= 4 && idx !== root.currentSourceIndex)
            root.currentSourceIndex = idx;
        else if (idx < 0 && root.currentSourceIndex !== -1)
            root.currentSourceIndex = -1;
    }

    function isScheme(value) {
        return root.schemeTypes.indexOf(String(value || "")) >= 0;
    }

    function isSortMode(value) {
        var mode = String(value || "");
        for (var i = 0; i < root.sortChoices.length; i++) {
            if (root.sortChoices[i].value === mode)
                return true;
        }
        return false;
    }

    function sortLabel(value) {
        var mode = String(value || "");
        for (var i = 0; i < root.sortChoices.length; i++) {
            if (root.sortChoices[i].value === mode)
                return root.sortChoices[i].label;
        }
        return root.sortChoices[0].label;
    }

    function setSortMode(value) {
        var mode = String(value || "");
        if (!root.isSortMode(mode))
            return false;
        root.sortMode = mode;
        return true;
    }

    function sortList(list) {
        var mode = root.sortMode;
        var out = list.slice();
        out.sort(function (a, b) {
            var d = 0;
            if (mode === "newest" || mode === "oldest") {
                d = (Number(a.mtime) || 0) - (Number(b.mtime) || 0);
                if (mode === "newest")
                    d = -d;
            } else if (mode === "name-asc" || mode === "name-desc") {
                d = a.file.toLowerCase().localeCompare(b.file.toLowerCase());
                if (mode === "name-desc")
                    d = -d;
            } else if (mode === "size-desc" || mode === "size-asc") {
                d = (Number(a.size) || 0) - (Number(b.size) || 0);
                if (mode === "size-desc")
                    d = -d;
            }
            if (d === 0)
                d = a.file.toLowerCase().localeCompare(b.file.toLowerCase());
            if (d === 0)
                d = a.path < b.path ? -1 : (a.path > b.path ? 1 : 0);
            return d;
        });
        return out;
    }

    function updateCurrentScheme(text) {
        var value = String(text || "").trim();
        if (!root.isScheme(value))
            value = root.defaultScheme;
        if (value !== root.currentScheme)
            root.currentScheme = value;
    }

    function parseSourceColors(text) {
        var lines = String(text || "").split("\n");
        var seen = {};
        var out = [];
        for (var i = 0; i < lines.length; i++) {
            var line = lines[i].replace(/\x1b\[[0-9;]*m/g, "").trim();
            var m = line.match(/^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/);
            if (!m)
                continue;
            var hex = line.toLowerCase();
            if (seen[hex])
                continue;
            seen[hex] = true;
            out.push(hex);
            if (out.length >= 5)
                break;
        }
        return out;
    }

    function cachedSourceColors(path) {
        if (!path)
            return [];
        var hit = root.sourceCache[path];
        return hit ? hit : [];
    }

    function startSourceProc(path) {
        root.sourceProcPath = path;
        root.sourceStreamDone = false;
        root.sourceExited = false;
        root.sourceExitCode = 0;
        root.sourceParsed = [];
        sourceColorProc.command = ["matugen", "image", path, "--show-source-colors"];
        sourceColorProc.running = true;
    }

    function finishSourceProc() {
        if (!root.sourceExited || !root.sourceStreamDone)
            return;

        var finishedPath = root.sourceProcPath;
        root.sourceProcPath = "";
        root.sourceExited = false;
        root.sourceStreamDone = false;

        var colors = root.sourceExitCode === 0 ? root.sourceParsed : [];
        if (finishedPath.length > 0 && colors.length > 0) {
            var nextCache = {};
            for (var key in root.sourceCache)
                nextCache[key] = root.sourceCache[key];
            nextCache[finishedPath] = colors;
            root.sourceCache = nextCache;
        }

        var pending = root.pendingSourcePath;
        root.pendingSourcePath = "";
        if (pending.length > 0) {
            root.sourceColorsPath = pending;
            root.sourceColors = [];
            root.sourceColorsLoading = true;
            root.sourceColorsRev++;
            root.startSourceProc(pending);
            return;
        }

        if (root.sourceColorsPath === finishedPath) {
            root.sourceColors = colors;
            root.sourceColorsLoading = false;
            root.sourceColorsRev++;
        }
    }

    function requestSourceColors(path) {
        if (!path) {
            root.pendingSourcePath = "";
            root.sourceColorsPath = "";
            root.sourceColors = [];
            root.sourceColorsLoading = false;
            root.sourceColorsRev++;
            return;
        }

        var cached = root.cachedSourceColors(path);
        if (cached.length > 0) {
            root.pendingSourcePath = "";
            root.sourceColorsPath = path;
            root.sourceColors = cached;
            root.sourceColorsLoading = false;
            root.sourceColorsRev++;
            return;
        }

        if (sourceColorProc.running) {
            if (path === root.sourceProcPath) {
                root.pendingSourcePath = "";
                root.sourceColorsPath = path;
                root.sourceColorsLoading = true;
                root.sourceColorsRev++;
                return;
            }
            root.sourceColorsPath = path;
            root.sourceColors = [];
            root.sourceColorsLoading = true;
            root.sourceColorsRev++;
            root.pendingSourcePath = path;
            return;
        }

        root.sourceColorsPath = path;
        root.sourceColors = [];
        root.sourceColorsLoading = true;
        root.sourceColorsRev++;
        root.startSourceProc(path);
    }

    function scan() {
        if (scanProc.running)
            return;
        root.scanning = true;
        scanProc.running = true;
    }

    function applyScan(text) {
        var lines = String(text || "").split("\n");
        var seen = {};
        var out = [];

        for (var i = 0; i < lines.length; i++) {
            var line = lines[i].replace(/\r$/, "");
            if (line.length === 0)
                continue;

            var tab = line.indexOf("\t");
            var size = 0;
            var mtime = 0;
            var path = line;
            var thumb = "";
            if (tab >= 0) {
                size = Number(line.slice(0, tab)) || 0;
                var rest = line.slice(tab + 1);
                var tab2 = rest.indexOf("\t");
                if (tab2 >= 0) {
                    mtime = Number(rest.slice(0, tab2)) || 0;
                    var rest2 = rest.slice(tab2 + 1);
                    var tab3 = rest2.indexOf("\t");
                    if (tab3 >= 0) {
                        path = rest2.slice(0, tab3);
                        thumb = rest2.slice(tab3 + 1).trim();
                    } else {
                        path = rest2;
                    }
                } else {
                    path = rest;
                }
            }
            path = path.trim();
            if (path.length === 0 || seen[path])
                continue;
            seen[path] = true;

            var file = path.split("/").pop();
            var dot = file.lastIndexOf(".");
            var stem = dot > 0 ? file.slice(0, dot) : file;
            var ext = dot >= 0 ? file.slice(dot + 1).toUpperCase() : "";
            var folder = path.split("/").slice(-2, -1)[0] || "";
            var name = stem.replace(/[_-]+/g, " ").replace(/\s+/g, " ").trim();
            if (name.length === 0)
                name = stem;

            out.push({
                path: path,
                file: file,
                name: name,
                ext: ext,
                size: size,
                sizeLabel: root.formatSize(size),
                mtime: mtime,
                folder: folder,
                thumb: thumb.length > 0 ? thumb : path,
                search: root.fold(file + " " + name + " " + folder)
            });
        }

        out.sort(function (a, b) {
            return a.file.toLowerCase().localeCompare(b.file.toLowerCase());
        });

        root.wallpapers = out;
        root.ready = true;
        root.scanning = false;
        root.rev++;
    }

    function filtered(query) {
        var q = root.fold(String(query || "").trim());
        if (q.length === 0)
            return root.sortList(root.wallpapers);
        var tokens = q.split(/\s+/);
        var out = [];
        for (var i = 0; i < root.wallpapers.length; i++) {
            var item = root.wallpapers[i];
            var ok = true;
            for (var t = 0; t < tokens.length; t++) {
                if (item.search.indexOf(tokens[t]) < 0) {
                    ok = false;
                    break;
                }
            }
            if (ok)
                out.push(item);
        }
        return root.sortList(out);
    }

    function find(path) {
        for (var i = 0; i < root.wallpapers.length; i++) {
            if (root.wallpapers[i].path === path)
                return root.wallpapers[i];
        }
        return null;
    }

    function collectError(line) {
        var clean = String(line || "").replace(/\x1b\[[0-9;]*m/g, "").trim();
        if (clean.length === 0)
            return;
        if (root.errorLines.length >= 12)
            return;
        var next = root.errorLines.slice();
        next.push(clean);
        root.errorLines = next;
    }

    function extractError() {
        var lines = root.errorLines || [];
        for (var i = 0; i < lines.length; i++) {
            var t = String(lines[i]).replace(/^\s*\d+:\s*/, "").trim();
            if (t.length === 0 || t === "Error" || t === "Error:")
                continue;
            if (t.indexOf("Backtrace") === 0)
                break;
            return t;
        }
        return "Failed to apply wallpaper";
    }

    function startApply(path, sourceIndex, scheme) {
        var schemeValue = root.isScheme(scheme) ? scheme : root.currentScheme;
        root.error = "";
        root.errorLines = [];
        root.applying = true;
        root.applyingPath = path;
        root.applyingSourceIndex = sourceIndex;
        root.applyingScheme = schemeValue;
        var cmd = [
            "bash",
            root.scriptPath,
            path,
            sourceIndex >= 0 ? String(sourceIndex) : "auto",
            schemeValue
        ];
        applyProc.command = cmd;
        applyProc.running = true;
    }

    function apply(path, sourceIndex, scheme) {
        if (!path)
            return;
        var idx = typeof sourceIndex === "number" ? sourceIndex : -1;
        var schemeValue = root.isScheme(scheme) ? scheme : root.currentScheme;
        if (root.applying) {
            root.queuedPath = path;
            root.queuedSourceIndex = idx;
            root.queuedScheme = schemeValue;
            return;
        }
        root.startApply(path, idx, schemeValue);
    }

    function randomPath(pool) {
        var src = pool && pool.length > 0 ? pool : root.wallpapers;
        if (!src || src.length === 0)
            return "";

        var paths = [];
        for (var i = 0; i < src.length; i++) {
            var p = typeof src[i] === "string" ? src[i] : src[i].path;
            if (!p)
                continue;
            if (p !== root.currentPath && p !== root.applyingPath && p !== root.queuedPath)
                paths.push(p);
        }
        if (paths.length === 0) {
            for (var j = 0; j < src.length; j++) {
                var all = typeof src[j] === "string" ? src[j] : src[j].path;
                if (all)
                    paths.push(all);
            }
        }
        if (paths.length === 0)
            return "";
        return paths[Math.floor(Math.random() * paths.length)];
    }

    function applyRandom(scheme) {
        var p = root.randomPath();
        if (p.length > 0)
            root.apply(p, 0, scheme);
        return p;
    }

    Component.onCompleted: scan()

    FileView {
        id: currentFile
        path: root.statePath
        watchChanges: true
        printErrors: false
        onLoaded: root.updateCurrent(currentFile.text())
        onFileChanged: reload()
    }

    FileView {
        id: currentSourceFile
        path: root.sourceStatePath
        watchChanges: true
        printErrors: false
        onLoaded: root.updateCurrentSource(currentSourceFile.text())
        onLoadFailed: root.updateCurrentSource("")
        onFileChanged: reload()
    }

    FileView {
        id: currentSchemeFile
        path: root.schemeStatePath
        watchChanges: true
        printErrors: false
        onLoaded: root.updateCurrentScheme(currentSchemeFile.text())
        onLoadFailed: root.updateCurrentScheme("")
        onFileChanged: reload()
    }

    Timer {
        id: screenSyncTimer
        interval: 250
        repeat: false
        onTriggered: root.syncWallpaper()
    }

    Connections {
        target: Quickshell
        function onScreensChanged() {
            screenSyncTimer.restart()
        }
    }

    Process {
        id: syncProc
        command: []
        running: false

        stdout: SplitParser {
            onRead: function (line) {}
        }

        stderr: SplitParser {
            onRead: function (line) {
                var text = line.trim();
                if (text.length > 0)
                    console.warn("Wallpaper sync:", text);
            }
        }

        onExited: function (exitCode, exitStatus) {
            root.syncing = false;
            if (exitCode !== 0)
                console.warn("Wallpaper sync failed:", exitCode);
            if (root.syncQueued) {
                root.syncQueued = false;
                root.syncWallpaper();
            }
        }
    }

    Process {
        id: scanProc
        command: ["bash", "-c", root.scanScript]
        running: false

        stdout: StdioCollector {
            id: scanOut
            waitForEnd: true
            onStreamFinished: root.applyScan(scanOut.text)
        }

        stderr: SplitParser {
            onRead: function (line) {
                var text = line.trim();
                if (text.length > 0)
                    console.warn("Wallpaper scan:", text);
            }
        }

        onExited: function (exitCode, exitStatus) {
            root.scanning = false;
            if (!root.ready) {
                root.ready = true;
                root.rev++;
            }
        }
    }

    Process {
        id: sourceColorProc
        command: []
        running: false

        stdout: StdioCollector {
            id: sourceColorOut
            waitForEnd: true
            onStreamFinished: {
                root.sourceParsed = root.parseSourceColors(sourceColorOut.text);
                root.sourceStreamDone = true;
                root.finishSourceProc();
            }
        }

        stderr: SplitParser {
            onRead: function (line) {}
        }

        onExited: function (exitCode, exitStatus) {
            root.sourceExitCode = exitCode;
            root.sourceExited = true;
            root.finishSourceProc();
        }
    }

    Process {
        id: applyProc
        command: []
        running: false

        stdout: SplitParser {
            onRead: function (line) {}
        }

        stderr: SplitParser {
            onRead: function (line) {
                root.collectError(line);
            }
        }

        onExited: function (exitCode, exitStatus) {
            var donePath = root.applyingPath;
            var doneSource = root.applyingSourceIndex;
            var doneScheme = root.applyingScheme;
            var ok = exitCode === 0;

            root.applying = false;
            root.applyingPath = "";
            root.applyingSourceIndex = -1;
            root.applyingScheme = "";

            if (ok) {
                root.error = "";
                root.errorLines = [];
                root.currentPath = donePath;
                root.currentSourceIndex = doneSource;
                root.currentScheme = root.isScheme(doneScheme) ? doneScheme : root.defaultScheme;
                root.rev++;
            } else {
                root.error = root.extractError();
            }

            var next = root.queuedPath;
            var nextSource = root.queuedSourceIndex;
            var nextScheme = root.queuedScheme;
            root.queuedPath = "";
            root.queuedSourceIndex = -1;
            root.queuedScheme = "";
            if (next.length > 0 && (next !== donePath || nextSource !== doneSource || nextScheme !== doneScheme || !ok)) {
                root.startApply(next, nextSource, nextScheme);
            } else if (root.syncQueued) {
                root.syncQueued = false;
                root.syncWallpaper();
            }
        }
    }
}
