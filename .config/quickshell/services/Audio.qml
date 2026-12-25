pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

Singleton {
    id: root

    readonly property var nodes: Pipewire.nodes ? Pipewire.nodes.values : []
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property bool ready: root.sink !== null && root.sink.ready === true && root.sink.audio !== null
    readonly property bool micReady: root.source !== null && root.source.ready === true && root.source.audio !== null

    readonly property int volume: root.ready ? Math.round(root.sink.audio.volume * 100) : 0
    readonly property bool muted: root.ready ? root.sink.audio.muted === true : false

    readonly property int micVolume: root.source && root.source.audio ? Math.round(root.source.audio.volume * 100) : 0
    readonly property bool micMuted: root.source && root.source.audio ? root.source.audio.muted === true : false

    readonly property var outputs: root.nodes.filter(function (n) {
        return n && n.isSink && !n.isStream && n.audio && typeof n.name === "string";
    })

    readonly property var inputs: root.nodes.filter(function (n) {
        return n && !n.isSink && !n.isStream && n.audio && typeof n.name === "string";
    })

    readonly property var streams: root.nodes.filter(function (n) {
        if (!n || !n.isStream || !n.audio || typeof n.name !== "string") {
            return false;
        }
        var cls = String((n.properties || ({}))["media.class"] || "");
        return cls.indexOf("Stream/Output") === 0;
    })

    readonly property var tracked: Pipewire.nodes.values.slice()

    property var cardProfiles: []
    property string cardsRaw: ""
    property bool panelOpen: false
    property string profileError: ""

    readonly property var outputChoices: root.buildChoices()

    property bool cardsBusy: false
    property bool cardsQueued: false
    property bool profileBusy: false
    property var pendingProfile: null
    property var queuedProfileChoice: null
    property var pendingSinkChoice: null
    property int sinkWaitTries: 0

    function label(node) {
        if (!node) {
            return "";
        }
        return node.description || node.nickname || node.name || "";
    }

    function streamName(node) {
        if (!node) {
            return "";
        }
        var p = node.properties || ({});
        return p["application.name"] || p["application.process.binary"] || node.name || "?";
    }

    function setVolume(percent) {
        if (!root.ready) {
            return;
        }
        root.sink.audio.volume = Math.max(0, Math.min(1, percent / 100));
    }

    function changeVolume(delta) {
        root.setVolume(root.volume + delta);
    }

    function toggleMute() {
        if (root.ready) {
            root.sink.audio.muted = !root.sink.audio.muted;
        }
    }

    function setMicVolume(percent) {
        if (!root.source || !root.source.audio) {
            return;
        }
        root.source.audio.volume = Math.max(0, Math.min(1, percent / 100));
    }

    function changeMicVolume(delta) {
        root.setMicVolume(root.micVolume + delta);
    }

    function toggleMicMute() {
        if (root.source && root.source.audio) {
            root.source.audio.muted = !root.source.audio.muted;
        }
    }

    function setOutput(node) {
        if (node) {
            Pipewire.preferredDefaultAudioSink = node;
        }
    }

    function setInput(node) {
        if (node) {
            Pipewire.preferredDefaultAudioSource = node;
        }
    }

    function profileOutputCategory(profileName) {
        var name = String(profileName || "");
        if (name.length === 0 || name === "off")
            return null;
        var parts = name.split("+");
        var out = "";
        for (var i = 0; i < parts.length; i++) {
            var part = parts[i];
            if (part.indexOf("input:") === 0)
                continue;
            if (part.indexOf("output:") !== 0)
                return null;
            if (out.length > 0)
                return null;
            out = part.slice(7);
        }
        if (out.length === 0)
            return null;
        if (out.indexOf("surround") >= 0 || out.indexOf("pro-audio") >= 0 || out.indexOf("extra") >= 0)
            return null;
        if (!/-stereo$/.test(out))
            return null;
        return {
            name: out,
            sinkProfile: out
        };
    }

    function categoryLabel(category) {
        if (category === "analog-stereo")
            return "Analog";
        if (category === "hdmi-stereo")
            return "HDMI";
        if (category === "iec958-stereo")
            return "S/PDIF";
        return String(category || "").replace(/-stereo$/, "").replace(/-/g, " ");
    }

    function cardLabel(card) {
        var props = card && card.properties ? card.properties : ({});
        return props["device.description"] || props["device.name"] || card.name || "Audio";
    }

    function categoryAvailable(card, category) {
        if (category !== "hdmi-stereo")
            return true;
        var ports = card.ports || ({});
        var foundAny = false;
        for (var portName in ports) {
            if (!Object.prototype.hasOwnProperty.call(ports, portName))
                continue;
            var lower = String(portName).toLowerCase();
            if (lower.indexOf("hdmi-output") !== 0 && lower.indexOf("displayport") !== 0)
                continue;
            foundAny = true;
            var info = ports[portName] || ({});
            if (String(info.availability || "").toLowerCase() === "available")
                return true;
        }
        return !foundAny;
    }

    function applyCards(text) {
        var raw = String(text || "").trim();
        if (raw === root.cardsRaw && (root.cardProfiles || []).length > 0)
            return;
        root.cardsRaw = raw;

        var parsed = [];
        try {
            parsed = JSON.parse(raw.length > 0 ? raw : "[]");
        } catch (e) {
            parsed = [];
        }
        if (!Array.isArray(parsed))
            parsed = [];

        var cards = [];
        for (var i = 0; i < parsed.length; i++) {
            var card = parsed[i] || ({});
            var profiles = card.profiles || ({});
            var best = ({});
            for (var profileName in profiles) {
                if (!Object.prototype.hasOwnProperty.call(profiles, profileName))
                    continue;
                var info = profiles[profileName] || ({});
                if (info.available !== true)
                    continue;
                var cat = root.profileOutputCategory(profileName);
                if (!cat)
                    continue;
                if (!root.categoryAvailable(card, cat.name))
                    continue;
                var hasAnalogInput = String(profileName).indexOf("input:analog-stereo") >= 0;
                var score = (Number(info.priority) || 0) + (hasAnalogInput ? 100000 : 0);
                if (!best[cat.name] || score > best[cat.name].score) {
                    best[cat.name] = {
                        name: profileName,
                        category: cat.name,
                        sinkProfile: cat.sinkProfile,
                        score: score
                    };
                }
            }

            var choices = [];
            var categories = Object.keys(best);
            categories.sort();
            for (var k = 0; k < categories.length; k++) {
                var category = categories[k];
                choices.push(best[category]);
            }

            cards.push({
                name: card.name || "",
                index: card.index,
                label: root.cardLabel(card),
                activeProfile: card.active_profile || "",
                choices: choices,
                multi: choices.length > 1
            });
        }
        root.cardProfiles = cards;
    }

    function refreshCards() {
        if (root.cardsBusy) {
            root.cardsQueued = true;
            return;
        }
        root.cardsBusy = true;
        cardsProc.command = ["pactl", "--format=json", "list", "cards"];
        cardsProc.running = false;
        cardsProc.running = true;
    }

    function buildChoices() {
        var list = [];
        var cards = root.cardProfiles || [];
        var hideCards = ({});

        for (var i = 0; i < cards.length; i++) {
            var card = cards[i];
            if (!card || !card.multi)
                continue;
            if (card.index !== undefined && card.index !== null)
                hideCards["id:" + String(card.index)] = true;
            var activeCat = root.profileOutputCategory(card.activeProfile);
            var choices = card.choices || [];
            for (var j = 0; j < choices.length; j++) {
                var choice = choices[j];
                list.push({
                    kind: "profile",
                    key: "profile:" + card.name + ":" + choice.category,
                    card: card.name,
                    cardIndex: card.index,
                    profile: choice.name,
                    sinkProfile: choice.sinkProfile,
                    category: choice.category,
                    label: card.label + " · " + root.categoryLabel(choice.category),
                    active: activeCat !== null && activeCat.name === choice.category
                });
            }
        }

        var sinks = root.outputs || [];
        for (var s = 0; s < sinks.length; s++) {
            var node = sinks[s];
            var props = node.properties || ({});
            var cardId = props["device.id"];
            if (cardId !== undefined && cardId !== null && hideCards["id:" + String(cardId)])
                continue;
            list.push({
                kind: "sink",
                key: "sink:" + node.name,
                name: node.name,
                node: node,
                label: root.label(node),
                active: root.sink !== null && root.sink.name === node.name
            });
        }
        return list;
    }

    function findSinkByName(name) {
        var outputs = root.outputs || [];
        for (var i = 0; i < outputs.length; i++) {
            if (outputs[i] && outputs[i].name === name)
                return outputs[i];
        }
        return null;
    }

    function findCardSink(cardIndex, sinkProfile, fallback) {
        var outputs = root.outputs || [];
        var loose = null;
        for (var i = 0; i < outputs.length; i++) {
            var node = outputs[i];
            if (!node)
                continue;
            var props = node.properties || ({});
            if (String(props["device.id"] !== undefined && props["device.id"] !== null ? props["device.id"] : "") !== String(cardIndex !== undefined && cardIndex !== null ? cardIndex : ""))
                continue;
            if (String(props["device.profile.name"] || "") === sinkProfile)
                return node;
            if (fallback && loose === null)
                loose = node;
        }
        return fallback ? loose : null;
    }

    function applyProfileChoice(choice) {
        if (!choice)
            return;
        if (root.profileBusy) {
            root.queuedProfileChoice = choice;
            return;
        }
        root.profileBusy = true;
        root.pendingProfile = choice;
        root.profileError = "";
        profileProc.command = ["pactl", "set-card-profile", choice.card, choice.profile];
        profileProc.running = false;
        profileProc.running = true;
    }

    function setOutputChoice(choice) {
        if (!choice)
            return;
        if (choice.kind === "profile") {
            if (choice.active && root.findCardSink(choice.cardIndex, choice.sinkProfile, false) !== null)
                return;
            root.applyProfileChoice(choice);
            return;
        }
        if (choice.kind === "sink") {
            root.pendingSinkChoice = null;
            sinkWaitTimer.stop();
            var node = root.findSinkByName(choice.name);
            if (node)
                Pipewire.preferredDefaultAudioSink = node;
        }
    }

    function waitForProfileSink(choice) {
        root.pendingSinkChoice = choice;
        root.sinkWaitTries = 0;
        sinkWaitTimer.restart();
    }

    Component.onCompleted: root.refreshCards()

    onPanelOpenChanged: {
        if (root.panelOpen) {
            root.refreshCards();
            cardsPoll.restart();
        } else {
            cardsPoll.stop();
        }
    }

    Timer {
        id: cardsPoll
        interval: 5000
        repeat: true
        running: false
        onTriggered: root.refreshCards()
    }

    Timer {
        id: sinkWaitTimer
        interval: 150
        repeat: true
        running: false

        onTriggered: {
            var choice = root.pendingSinkChoice;
            if (!choice) {
                sinkWaitTimer.stop();
                return;
            }
            root.sinkWaitTries++;
            var fallback = root.sinkWaitTries > 15;
            var node = root.findCardSink(choice.cardIndex, choice.sinkProfile, fallback);
            if (node && node.ready === true) {
                Pipewire.preferredDefaultAudioSink = node;
                root.pendingSinkChoice = null;
                sinkWaitTimer.stop();
                root.refreshCards();
                return;
            }
            if (root.sinkWaitTries >= 40) {
                root.pendingSinkChoice = null;
                sinkWaitTimer.stop();
            }
        }
    }

    Process {
        id: cardsProc
        command: ["pactl", "--format=json", "list", "cards"]
        running: false

        stdout: StdioCollector {
            id: cardsOut
            waitForEnd: true
            onStreamFinished: root.applyCards(cardsOut.text)
        }

        stderr: SplitParser {
            onRead: function (line) {}
        }

        onExited: function (exitCode, exitStatus) {
            root.cardsBusy = false;
            if (root.cardsQueued) {
                root.cardsQueued = false;
                root.refreshCards();
            }
        }
    }

    Process {
        id: profileProc
        command: []
        running: false

        stdout: StdioCollector {
            id: profileOut
            waitForEnd: true
        }

        stderr: StdioCollector {
            id: profileErrOut
            waitForEnd: true
        }

        onExited: function (exitCode, exitStatus) {
            var pending = root.pendingProfile;
            var next = root.queuedProfileChoice;
            root.pendingProfile = null;
            root.queuedProfileChoice = null;
            root.profileBusy = false;

            if (exitCode !== 0) {
                var detail = String(profileErrOut.text || "").trim();
                root.profileError = detail.length > 0 ? detail.split("\n")[0] : ("pactl exited with " + exitCode);
                console.warn("Audio profile switch failed:", root.profileError);
                root.refreshCards();
            } else {
                root.profileError = "";
                root.refreshCards();
                if (pending)
                    root.waitForProfileSink(pending);
            }

            if (next)
                root.applyProfileChoice(next);
        }
    }

    PwObjectTracker {
        objects: root.tracked
    }
}
