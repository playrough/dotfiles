pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Application index for the launcher. DesktopEntries loads .desktop files
// asynchronously, so the index is rebuilt whenever the model changes and is
// exposed as plain snapshots that QML bindings can diff cheaply.
Singleton {
    id: root

    property var apps: []
    property int rev: 0
    property bool ready: false
    property var groupCounts: ({
            "all": 0
        })

    readonly property var groups: [
        {
            id: "all",
            label: "ALL"
        },
        {
            id: "dev",
            label: "DEVELOPMENT"
        },
        {
            id: "internet",
            label: "INTERNET"
        },
        {
            id: "media",
            label: "MEDIA"
        },
        {
            id: "office",
            label: "OFFICE"
        },
        {
            id: "system",
            label: "SYSTEM"
        },
        {
            id: "other",
            label: "OTHER"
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

    function groupFor(entry) {
        var cats = [];
        var raw = entry && entry.categories ? entry.categories : [];
        for (var i = 0; i < raw.length; i++)
            cats.push(String(raw[i]));

        function hasAny(list) {
            for (var a = 0; a < list.length; a++) {
                if (cats.indexOf(list[a]) >= 0)
                    return true;
            }
            return false;
        }

        if (hasAny(["Development", "Building", "IDE", "RevisionControl"]))
            return "dev";
        if (hasAny(["Network", "WebBrowser", "FileTransfer", "Chat", "InstantMessaging", "Email", "News", "P2P"]))
            return "internet";
        if (hasAny(["AudioVideo", "Audio", "Video", "Player", "Music", "TV", "Graphics", "Photography", "2DGraphics", "3DGraphics", "RasterGraphics", "VectorGraphics", "Scanning", "Recorder"]))
            return "media";
        if (hasAny(["Office", "Viewer", "TextEditor", "Spreadsheet", "WordProcessor", "Presentation", "Education", "Science", "Math"]))
            return "office";
        if (hasAny(["System", "Settings", "DesktopSettings", "Monitor", "FileManager", "FileTools", "TerminalEmulator", "ConsoleOnly", "Utility", "Accessibility", "HardwareSettings", "PackageManager", "Security"]))
            return "system";
        return "other";
    }

    function makeRecord(entry) {
        if (!entry || entry.noDisplay === true)
            return null;

        var name = String(entry.name || "").trim();
        if (name.length === 0)
            return null;

        var generic = String(entry.genericName || "").trim();
        var comment = String(entry.comment || "").trim();
        var id = String(entry.id || "");
        var icon = String(entry.icon || "");
        var group = root.groupFor(entry);

        var catList = [];
        var rawCats = entry.categories || [];
        for (var c = 0; c < rawCats.length; c++)
            catList.push(String(rawCats[c]));

        var keywords = [];
        var rawKeywords = entry.keywords || [];
        for (var k = 0; k < rawKeywords.length; k++)
            keywords.push(String(rawKeywords[k]));

        var haystack = root.fold([name, generic, comment, id, catList.join(" "), keywords.join(" ")].join(" "));

        return {
            entry: entry,
            id: id,
            name: name,
            genericName: generic,
            comment: comment,
            icon: icon,
            categories: catList,
            keywords: keywords,
            runInTerminal: entry.runInTerminal === true,
            group: group,
            nameLower: root.fold(name),
            genericLower: root.fold(generic),
            keywordsLower: root.fold(keywords.join(" ")),
            search: haystack
        };
    }

    function refresh() {
        var values = [];
        try {
            values = DesktopEntries.applications ? DesktopEntries.applications.values : [];
        } catch (e) {
            values = [];
        }

        var out = [];
        var counts = {
            "all": 0
        };

        for (var i = 0; i < values.length; i++) {
            var rec = root.makeRecord(values[i]);
            if (!rec)
                continue;
            out.push(rec);
            counts["all"] = (counts["all"] || 0) + 1;
            counts[rec.group] = (counts[rec.group] || 0) + 1;
        }

        out.sort(function (a, b) {
            return a.nameLower.localeCompare(b.nameLower);
        });

        root.apps = out;
        root.groupCounts = counts;
        root.ready = true;
        root.rev++;
    }

    function subtitle(app) {
        if (!app)
            return "";
        return app.genericName || app.comment || "";
    }

    function iconSource(app) {
        var name = (app && app.icon && app.icon.length > 0) ? app.icon : "application-x-executable";
        return Quickshell.iconPath(name, "application-x-executable");
    }

    function filtered(query, group) {
        var q = root.fold(String(query || "").trim());
        var tokens = q.length > 0 ? q.split(/\s+/) : [];
        var cat = group && group.length > 0 ? group : "all";
        var scored = [];

        for (var i = 0; i < root.apps.length; i++) {
            var app = root.apps[i];
            if (cat !== "all" && app.group !== cat)
                continue;

            var ok = true;
            for (var t = 0; t < tokens.length; t++) {
                if (app.search.indexOf(tokens[t]) < 0) {
                    ok = false;
                    break;
                }
            }
            if (!ok)
                continue;

            var score = 0;
            if (q.length > 0) {
                if (app.nameLower === q)
                    score += 100;
                else if (app.nameLower.indexOf(q) === 0)
                    score += 70;
                else if (app.nameLower.indexOf(q) >= 0)
                    score += 35;

                var words = app.nameLower.split(/[\s\-_/]+/);
                for (var w = 0; w < words.length; w++) {
                    if (words[w].indexOf(q) === 0) {
                        score += 20;
                        break;
                    }
                }
                if (app.genericLower.indexOf(q) >= 0)
                    score += 10;
                if (app.keywordsLower.indexOf(q) >= 0)
                    score += 6;
            }

            scored.push({
                app: app,
                score: score
            });
        }

        scored.sort(function (a, b) {
            if (b.score !== a.score)
                return b.score - a.score;
            return a.app.nameLower.localeCompare(b.app.nameLower);
        });

        var out = [];
        for (var s = 0; s < scored.length; s++)
            out.push(scored[s].app);
        return out;
    }

    function terminalArgv() {
        var term = "";
        try {
            term = String(Quickshell.env("TERMINAL") || "").trim();
        } catch (e) {
            term = "";
        }
        if (term.length === 0)
            return ["kitty"];
        return term.split(/\s+/);
    }

    function buildCommand(app) {
        var entry = app && app.entry ? app.entry : app;
        if (!entry)
            return [];

        var argv = [];
        var cmd = entry.command || [];
        for (var i = 0; i < cmd.length; i++) {
            var part = String(cmd[i]);
            if (part.length > 0)
                argv.push(part);
        }
        if (argv.length === 0)
            return [];

        if (entry.runInTerminal === true)
            return root.terminalArgv().concat(["--"]).concat(argv);
        return argv;
    }

    function launch(app) {
        var entry = app && app.entry ? app.entry : app;
        if (!entry)
            return false;

        var argv = root.buildCommand(entry);
        if (argv.length === 0) {
            if (entry.id) {
                Quickshell.execDetached(["gtk-launch", String(entry.id)]);
                return true;
            }
            return false;
        }

        Quickshell.execDetached(argv);
        return true;
    }

    Component.onCompleted: refresh()

    Connections {
        target: DesktopEntries

        function onApplicationsChanged() {
            root.refresh();
        }
    }

    Timer {
        interval: 600
        running: true
        repeat: false
        onTriggered: if (!root.ready)
            root.refresh()
    }
}
