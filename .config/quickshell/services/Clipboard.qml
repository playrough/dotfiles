pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Clipboard history + emoji index shared by the clipboard panel.
// History is captured from the Wayland selection by the watcher script, supports
// text and png/jpeg/webp images, and persists under $XDG_STATE_HOME/nshell.
Singleton {
    id: root

    property var history: []
    property bool loaded: false
    property bool dirty: false
    property var pendingEvents: []
    property int rev: 0
    property string lastError: ""

    property var emojiRecent: []
    property var emojis: []
    property bool emojisReady: false
    property int emojiRev: 0

    readonly property int maxHistory: 100
    readonly property int maxEmojiRecent: 28
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/nshell"
    readonly property string storePath: root.stateDir + "/clipboard.json"
    readonly property string imageDir: root.stateDir + "/clipboard/images"
    readonly property string watchScriptPath: Quickshell.shellPath("scripts/clipboard-watch.py")
    readonly property string emojiPath: Quickshell.shellPath("modules/clipboard/emoji.json")
    readonly property var storeFile: storeLoader.item

    readonly property var emojiCategories: [
        {
            id: "all",
            label: "ALL",
            icon: "apps"
        },
        {
            id: "recent",
            label: "RECENT",
            icon: "history"
        },
        {
            id: "people",
            label: "PEOPLE",
            icon: "mood"
        },
        {
            id: "nature",
            label: "NATURE",
            icon: "eco"
        },
        {
            id: "animals",
            label: "ANIMALS",
            icon: "pets"
        },
        {
            id: "food",
            label: "FOOD",
            icon: "restaurant"
        },
        {
            id: "activity",
            label: "ACTIVITY",
            icon: "sports_esports"
        },
        {
            id: "travel",
            label: "TRAVEL",
            icon: "flight"
        },
        {
            id: "objects",
            label: "OBJECTS",
            icon: "lightbulb"
        },
        {
            id: "symbols",
            label: "SYMBOLS",
            icon: "tag"
        },
        {
            id: "flags",
            label: "FLAGS",
            icon: "flag"
        }
    ]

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

    function previewText(text) {
        var clean = String(text || "").replace(/\s+/g, " ").trim();
        if (clean.length === 0)
            clean = "(whitespace)";
        if (clean.length > 260)
            clean = clean.slice(0, 260) + "…";
        return clean;
    }

    function makeItem(data) {
        if (!data || typeof data !== "object")
            return null;
        var kind = String(data.kind || "");
        if (kind !== "text" && kind !== "image")
            return null;
        var hash = String(data.key || "").replace(/^(text|image):/, "");
        if (hash.length === 0)
            return null;
        var key = kind + ":" + hash;
        if (kind === "text") {
            var text = String(data.text || "");
            if (text.trim().length === 0)
                return null;
            var lines = text.split(/\r?\n/).length;
            return {
                key: key,
                kind: "text",
                text: text,
                imagePath: "",
                mime: "text/plain",
                time: Number(data.time) || Date.now(),
                preview: root.previewText(text),
                chars: text.length,
                lines: lines
            };
        }
        var path = String(data.imagePath || data.path || "");
        if (path.length === 0)
            return null;
        var mime = String(data.mime || "image/png");
        return {
            key: key,
            kind: "image",
            text: "",
            imagePath: path,
            mime: mime,
            bytes: Math.max(0, Number(data.bytes) || 0),
            time: Number(data.time) || Date.now(),
            preview: "Image",
            chars: 0,
            lines: 1
        };
    }

    function normalizeSaved(data) {
        if (!data || typeof data !== "object")
            return null;
        if (!data.imagePath && data.path)
            data = Object.assign({}, data, {
                imagePath: data.path
            });
        var item = root.makeItem(data);
        if (item)
            item.time = Number(data.time) || item.time;
        return item;
    }

    function loadStore(text) {
        if (root.loaded)
            return;

        var items = [];
        var recent = [];
        if (text && text.trim().length > 0) {
            try {
                var data = JSON.parse(text);
                if (data && Array.isArray(data.history))
                    items = data.history;
                if (data && Array.isArray(data.emojiRecent))
                    recent = data.emojiRecent;
            } catch (e) {
                items = [];
            }
        }

        var out = [];
        for (var i = 0; i < items.length && out.length < root.maxHistory; ++i) {
            var item = root.normalizeSaved(items[i]);
            if (item)
                out.push(item);
        }

        var recentOut = [];
        for (var j = 0; j < recent.length && recentOut.length < root.maxEmojiRecent; ++j) {
            var glyph = String(recent[j] || "");
            if (glyph.length > 0 && recentOut.indexOf(glyph) < 0)
                recentOut.push(glyph);
        }

        root.history = out;
        root.emojiRecent = recentOut;
        root.finishLoad();
    }

    function finishLoad() {
        if (root.loaded)
            return;
        root.loaded = true;

        var queued = root.pendingEvents;
        root.pendingEvents = [];
        for (var i = 0; i < queued.length; ++i)
            root.handleClipboardEvent(queued[i]);

        if (root.dirty)
            root.scheduleSave();
        root.rev++;
        root.emojiRev++;
    }

    function scheduleSave() {
        root.dirty = true;
        if (root.loaded)
            saveTimer.restart();
    }

    function writeStore() {
        if (!root.loaded || !root.storeFile)
            return;
        root.dirty = false;
        root.storeFile.setText(JSON.stringify({
            version: 1,
            history: root.history,
            emojiRecent: root.emojiRecent
        }));
    }

    function handleWatchLine(line) {
        var raw = String(line || "");
        if (raw.indexOf("NSHCLIP\t") !== 0)
            return;
        var payload = raw.slice(8);
        try {
            root.handleClipboardEvent(JSON.parse(payload));
        } catch (e) {
            console.warn("Clipboard: invalid watch payload:", e);
        }
    }

    function handleClipboardEvent(event) {
        if (!event)
            return;
        if (!root.loaded) {
            root.pendingEvents = root.pendingEvents.concat([event]);
            return;
        }

        var item = root.makeItem({
            kind: event.kind,
            key: event.key,
            text: event.text,
            imagePath: event.path,
            mime: event.mime,
            bytes: event.bytes,
            time: Date.now()
        });
        if (!item)
            return;

        var next = [item];
        for (var i = 0; i < root.history.length; ++i) {
            var old = root.history[i];
            if (!old || old.key === item.key)
                continue;
            next.push(old);
        }

        var dropped = next.slice(root.maxHistory);
        if (next.length > root.maxHistory)
            next = next.slice(0, root.maxHistory);
        root.removeImageFiles(dropped);

        root.history = next;
        root.rev++;
        root.scheduleSave();
    }

    function removeImageFiles(items) {
        if (!items || items.length === 0)
            return;
        var paths = [];
        for (var i = 0; i < items.length; ++i) {
            var item = items[i];
            if (item && item.kind === "image" && item.imagePath)
                paths.push(item.imagePath);
        }
        if (paths.length > 0)
            Quickshell.execDetached(["rm", "-f", "--"].concat(paths));
    }

    function copyText(text) {
        var value = String(text || "");
        if (value.length === 0)
            return false;
        Quickshell.execDetached(["bash", "-c", "printf '%s' \"$1\" | wl-copy", "_", value]);
        return true;
    }

    function copyImage(path, mime) {
        var p = String(path || "");
        if (p.length === 0)
            return false;
        var type = String(mime || "image/png");
        Quickshell.execDetached(["bash", "-c", "wl-copy --type \"$2\" < \"$1\"", "_", p, type]);
        return true;
    }

    function copyItem(item) {
        if (!item) {
            root.lastError = "Nothing to copy";
            return false;
        }
        if (item.kind === "image")
            return root.copyImage(item.imagePath, item.mime);
        return root.copyText(item.text);
    }

    function copyEmoji(emoji) {
        var glyph = String(emoji || "");
        if (glyph.length === 0)
            return false;
        var ok = root.copyText(glyph);
        if (!ok)
            return false;

        var next = [glyph];
        for (var i = 0; i < root.emojiRecent.length; ++i) {
            if (root.emojiRecent[i] !== glyph)
                next.push(root.emojiRecent[i]);
        }
        root.emojiRecent = next.slice(0, root.maxEmojiRecent);
        root.emojiRev++;
        root.scheduleSave();
        return true;
    }

    function deleteItem(key) {
        var target = String(key || "");
        if (target.length === 0)
            return;
        var next = [];
        var dropped = [];
        for (var i = 0; i < root.history.length; ++i) {
            var item = root.history[i];
            if (item && item.key === target) {
                dropped.push(item);
                continue;
            }
            if (item)
                next.push(item);
        }
        if (dropped.length === 0)
            return;
        root.removeImageFiles(dropped);
        root.history = next;
        root.rev++;
        root.scheduleSave();
    }

    function clearHistory() {
        if (root.history.length === 0)
            return;
        root.removeImageFiles(root.history);
        root.history = [];
        root.rev++;
        root.scheduleSave();
    }

    function formatBytes(bytes) {
        var n = Math.max(0, Number(bytes) || 0);
        if (n <= 0)
            return "";
        if (n < 1024)
            return n + " B";
        if (n < 1024 * 1024)
            return (n / 1024).toFixed(n < 10240 ? 1 : 0) + " KB";
        return (n / (1024 * 1024)).toFixed(1) + " MB";
    }

    function itemMeta(item) {
        if (!item)
            return "";
        var when = root.relativeTime(item.time);
        if (item.kind === "image") {
            var ext = String(item.mime || "image/png").split("/").pop().toUpperCase();
            var meta = "IMAGE · " + ext;
            var size = root.formatBytes(item.bytes);
            if (size.length > 0)
                meta += " · " + size;
            return meta + " · " + when;
        }
        var textMeta = "TEXT · " + item.chars + " chars";
        if (item.lines > 1)
            textMeta += " · " + item.lines + " lines";
        return textMeta + " · " + when;
    }

    function relativeTime(ts) {
        var diff = Math.max(0, Date.now() - (Number(ts) || 0));
        if (diff < 60000)
            return "now";
        var mins = Math.floor(diff / 60000);
        if (mins < 60)
            return mins + "m ago";
        var hours = Math.floor(mins / 60);
        if (hours < 24)
            return hours + "h ago";
        var days = Math.floor(hours / 24);
        if (days < 7)
            return days + "d ago";
        var d = new Date(Number(ts) || Date.now());
        return String(d.getDate()).padStart(2, "0") + "/" + String(d.getMonth() + 1).padStart(2, "0");
    }

    function filteredItems(query, filter) {
        var kindFilter = String(filter || "all");
        var q = root.fold(String(query || "").trim());
        var tokens = q.length > 0 ? q.split(/\s+/) : [];
        var out = [];
        for (var i = 0; i < root.history.length; ++i) {
            var item = root.history[i];
            if (!item)
                continue;
            if (kindFilter !== "all" && item.kind !== kindFilter)
                continue;

            if (tokens.length > 0) {
                var haystack = item.kind === "text" ? root.fold(item.text) : "image picture screenshot png jpg jpeg webp";
                var ok = true;
                for (var t = 0; t < tokens.length; ++t) {
                    if (haystack.indexOf(tokens[t]) < 0) {
                        ok = false;
                        break;
                    }
                }
                if (!ok)
                    continue;
            }
            out.push(item);
        }
        return out;
    }

    function loadEmojiData(text) {
        var parsed = [];
        try {
            parsed = JSON.parse(text);
        } catch (e) {
            console.warn("Clipboard: failed to parse emoji data:", e);
            parsed = [];
        }
        if (!Array.isArray(parsed))
            parsed = [];

        var out = [];
        for (var i = 0; i < parsed.length; ++i) {
            var raw = parsed[i];
            if (!raw || !raw.emoji)
                continue;
            var name = String(raw.name || "");
            var keywords = Array.isArray(raw.keywords) ? raw.keywords : [];
            var category = String(raw.category || "other");
            var searchParts = [name, keywords.join(" "), category];
            out.push({
                emoji: String(raw.emoji),
                name: name,
                keywords: keywords,
                category: category,
                search: root.fold(searchParts.join(" ")),
                nameFold: root.fold(name),
                order: i
            });
        }
        root.emojis = out;
        root.emojisReady = true;
        root.emojiRev++;
    }

    function finishEmojiLoad() {
        if (root.emojisReady)
            return;
        root.emojisReady = true;
        root.emojiRev++;
    }

    function filteredEmojis(query, category) {
        var q = root.fold(String(query || "").trim());
        var cat = String(category || "all");

        if (q.length === 0 && cat === "recent") {
            var recentOut = [];
            for (var r = 0; r < root.emojiRecent.length; ++r) {
                var glyph = root.emojiRecent[r];
                for (var e = 0; e < root.emojis.length; ++e) {
                    if (root.emojis[e].emoji === glyph) {
                        recentOut.push(root.emojis[e]);
                        break;
                    }
                }
            }
            return recentOut;
        }

        if (q.length === 0) {
            if (cat === "all")
                return root.emojis.slice();
            var catOut = [];
            for (var c = 0; c < root.emojis.length; ++c) {
                if (root.emojis[c].category === cat)
                    catOut.push(root.emojis[c]);
            }
            return catOut;
        }

        var tokens = q.split(/\s+/);
        var scored = [];
        for (var i = 0; i < root.emojis.length; ++i) {
            var item = root.emojis[i];
            var ok = true;
            for (var t = 0; t < tokens.length; ++t) {
                if (item.search.indexOf(tokens[t]) < 0) {
                    ok = false;
                    break;
                }
            }
            if (!ok)
                continue;

            var score = 0;
            if (item.nameFold === q)
                score += 100;
            else if (item.nameFold.indexOf(q) === 0)
                score += 70;
            else if (item.nameFold.indexOf(q) >= 0)
                score += 35;
            if (item.search.indexOf(q) === 0)
                score += 10;
            scored.push({
                item: item,
                score: score,
                order: item.order
            });
        }
        scored.sort(function (a, b) {
            if (b.score !== a.score)
                return b.score - a.score;
            return a.order - b.order;
        });
        var out = [];
        for (var s = 0; s < scored.length; ++s)
            out.push(scored[s].item);
        return out;
    }

    function categoryLabel(id) {
        for (var i = 0; i < root.emojiCategories.length; ++i) {
            if (root.emojiCategories[i].id === id)
                return root.emojiCategories[i].label;
        }
        return String(id || "").toUpperCase();
    }

    Process {
        id: mkdirProc
        command: ["mkdir", "-p", root.imageDir]
        running: true
        onExited: {
            storeLoader.active = true;
            emojiLoader.active = true;
        }
    }

    Loader {
        id: storeLoader
        active: false

        onLoaded: if (item)
            item.reload()

        sourceComponent: Component {
            FileView {
                id: storeFile
                path: root.storePath
                printErrors: false

                onLoaded: root.loadStore(storeFile.text())
                onLoadFailed: root.finishLoad()
            }
        }
    }

    Loader {
        id: emojiLoader
        active: false

        onLoaded: if (item)
            item.reload()

        sourceComponent: Component {
            FileView {
                id: emojiFile
                path: root.emojiPath
                printErrors: false

                onLoaded: root.loadEmojiData(emojiFile.text())
                onLoadFailed: {
                    console.warn("Clipboard: emoji data not found at", root.emojiPath);
                    root.finishEmojiLoad();
                }
            }
        }
    }

    Timer {
        id: saveTimer
        interval: 250
        repeat: false
        onTriggered: root.writeStore()
    }

    Process {
        id: watchProc
        command: ["python3", root.watchScriptPath]
        running: true

        stdout: SplitParser {
            onRead: function (line) {
                root.handleWatchLine(line);
            }
        }

        stderr: SplitParser {
            onRead: function (line) {
                var text = String(line || "").trim();
                if (text.length > 0)
                    console.warn("Clipboard watch:", text);
            }
        }

        onExited: function (exitCode) {
            if (exitCode !== 0)
                console.warn("Clipboard watch exited:", exitCode);
        }
    }
}
