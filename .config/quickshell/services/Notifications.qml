pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

Singleton {
    id: root

    property bool dnd: false
    property int popupDuration: 5000
    property int maxPopups: 4
    property int maxHistory: 100

    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/nshell"
    readonly property string storePath: root.stateDir + "/notifications.json"

    // Persisted history, newest first.
    // Record fields:
    // key, appName, appIcon, summary, body, time, urgency, critical, read, actions
    property var history: []

    // Active toast objects (live Quickshell Notification objects), newest first.
    property var popups: []
    property var arrivalMs: ({})
    property var expireAt: ({})
    property var remainingMs: ({})

    // Live notification lookup for the current session.
    property var liveByKey: ({})      // history key -> Notification
    property var keyByLiveId: ({})    // Notification.id -> history key

    property int seq: 0
    property bool loaded: false
    property bool dirty: false
    property var pending: []
    property var storeFile: storeLoader.item

    readonly property int unreadCount: {
        var count = 0;
        for (var i = 0; i < root.history.length; i++) {
            if (root.history[i] && !root.history[i].read)
                count++;
        }
        return count;
    }

    NotificationServer {
        id: server
        keepOnReload: true
        persistenceSupported: false
        bodySupported: true
        bodyMarkupSupported: false
        bodyHyperlinksSupported: false
        bodyImagesSupported: false
        actionsSupported: true
        actionIconsSupported: false
        imageSupported: false
        inlineReplySupported: false

        onNotification: function (notification) {
            root.handleNotification(notification);
        }
    }

    // Create the state directory before touching the store file.
    Process {
        id: mkdirProc
        command: ["mkdir", "-p", root.stateDir]
        running: true
        onExited: function (exitCode) {
            storeLoader.active = true;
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

    Timer {
        id: saveTimer
        interval: 250
        repeat: false
        onTriggered: root.writeStore()
    }

    function timeLabel(ts) {
        var d = new Date(ts || Date.now());
        return String(d.getHours()).padStart(2, "0") + ":" + String(d.getMinutes()).padStart(2, "0");
    }

    function actionsSnapshot(n) {
        var src = (n && n.actions) || [];
        var out = [];
        for (var i = 0; i < src.length; i++) {
            if (!src[i])
                continue;
            out.push({
                identifier: String(src[i].identifier || ""),
                text: String(src[i].text || "")
            });
        }
        return out;
    }

    function normalizeRecord(r) {
        if (!r || typeof r !== "object")
            return null;

        var actions = [];
        var srcActions = Array.isArray(r.actions) ? r.actions : [];
        for (var i = 0; i < srcActions.length; i++) {
            var a = srcActions[i];
            if (!a)
                continue;
            actions.push({
                identifier: String(a.identifier || ""),
                text: String(a.text || "")
            });
        }

        return {
            key: String(r.key || ("n-" + Date.now() + "-" + (++root.seq))),
            appName: String(r.appName || ""),
            appIcon: String(r.appIcon || ""),
            summary: String(r.summary || ""),
            body: String(r.body || ""),
            time: Number(r.time) || Date.now(),
            urgency: Number(r.urgency) || 0,
            critical: r.critical === true || Number(r.urgency) === 2,
            read: r.read === true,
            actions: actions
        };
    }

    function loadStore(text) {
        if (root.loaded)
            return;

        var arr = [];
        var savedSeq = 0;

        if (text && text.trim().length > 0) {
            try {
                var data = JSON.parse(text);
                if (Array.isArray(data)) {
                    arr = data;
                } else if (data && Array.isArray(data.history)) {
                    arr = data.history;
                    savedSeq = Number(data.seq) || 0;
                }
            } catch (e) {
                arr = [];
            }
        }

        if (savedSeq > root.seq)
            root.seq = savedSeq;

        var out = [];
        for (var i = 0; i < arr.length && out.length < root.maxHistory; i++) {
            var rec = root.normalizeRecord(arr[i]);
            if (rec)
                out.push(rec);
        }

        root.history = out;
        root.finishLoad();
    }

    function finishLoad() {
        if (root.loaded)
            return;

        root.loaded = true;

        var queued = root.pending;
        root.pending = [];
        for (var i = 0; i < queued.length; i++)
            root.handleNotification(queued[i]);

        if (root.dirty)
            root.scheduleSave();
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
            seq: root.seq,
            history: root.history
        }));
    }

    function popupTtl(n) {
        if (!n)
            return 0;
        if (n.urgency === NotificationUrgency.Critical)
            return -1;
        var et = Number(n.expireTimeout);
        if (!isFinite(et) || et === 0)
            return -1;
        if (et < 0)
            return root.popupDuration;
        return Math.min(root.popupDuration, et);
    }

    function popupRemaining(n, now) {
        if (!n)
            return 0;

        now = now === undefined ? Date.now() : now;

        var due = root.expireAt[n.id];
        if (due !== undefined)
            return Math.max(0, due - now);

        var rem = root.remainingMs[n.id];
        if (rem !== undefined)
            return Math.max(0, Number(rem) || 0);

        return 0;
    }

    function popupProgress(n, now) {
        var ttl = root.popupTtl(n);
        if (ttl < 0)
            return 1;

        return Math.max(0, Math.min(1,
            root.popupRemaining(n, now) / Math.max(1, ttl)));
    }

    function sameContent(a, b) {
        return (a.appName || "") === (b.appName || "") && (a.summary || "") === (b.summary || "") && (a.body || "") === (b.body || "");
    }

    function handleNotification(n) {
        if (!n)
            return;

        n.tracked = true;

        if (!root.loaded) {
            root.pending = root.pending.concat([n]);
            return;
        }

        var now = Date.now();
        var rec = {
            key: "n-" + now + "-" + (++root.seq),
            appName: n.appName || "",
            appIcon: n.appIcon || "",
            summary: n.summary || "",
            body: n.body || "",
            time: now,
            urgency: Number(n.urgency) || 0,
            critical: n.urgency === NotificationUrgency.Critical,
            read: false,
            actions: root.actionsSnapshot(n)
        };

        root.history = [rec].concat(root.history).slice(0, root.maxHistory);

        var times = Object.assign({}, root.arrivalMs);
        times[n.id] = now;
        root.arrivalMs = times;

        var byKey = Object.assign({}, root.liveByKey);
        byKey[rec.key] = n;
        root.liveByKey = byKey;

        var byId = Object.assign({}, root.keyByLiveId);
        byId[n.id] = rec.key;
        root.keyByLiveId = byId;

        n.closed.connect(function () {
            root.onClosed(n);
        });

        root.scheduleSave();

        if (!root.dnd)
            root.addPopup(n);
    }

    function onClosed(n) {
        if (!n)
            return;

        var key = root.keyByLiveId[n.id];
        if (key) {
            var byKey = Object.assign({}, root.liveByKey);
            delete byKey[key];
            root.liveByKey = byKey;

            var byId = Object.assign({}, root.keyByLiveId);
            delete byId[n.id];
            root.keyByLiveId = byId;
        }

        root.removePopup(n);

        var times = Object.assign({}, root.arrivalMs);
        delete times[n.id];
        root.arrivalMs = times;

        // History record intentionally stays; sender-close does not mark read.
    }

    function addPopup(n) {
        if (!n)
            return;

        var list = [];
        for (var i = 0; i < root.popups.length; i++) {
            var p = root.popups[i];
            if (!p)
                continue;
            if (p.id === n.id || root.sameContent(p, n))
                continue;
            list.push(p);
        }

        list.unshift(n);
        if (list.length > root.maxPopups)
            list = list.slice(0, root.maxPopups);

        var kept = {};
        for (var k = 0; k < list.length; k++)
            kept[list[k].id] = true;

        var e = Object.assign({}, root.expireAt);
        var rem = Object.assign({}, root.remainingMs);

        for (var id in e) {
            if (!kept[id])
                delete e[id];
        }
        for (var rid in rem) {
            if (!kept[rid])
                delete rem[rid];
        }

        var ttl = root.popupTtl(n);
        if (ttl >= 0)
            e[n.id] = Date.now() + ttl;
        else
            delete e[n.id];

        // A new/replaced notification starts with a fresh countdown.
        delete rem[n.id];

        root.expireAt = e;
        root.remainingMs = rem;
        root.popups = list;
    }

    function removePopup(n) {
        if (!n)
            return;

        var list = [];
        var removed = false;
        for (var i = 0; i < root.popups.length; i++) {
            var p = root.popups[i];
            if (p && (p === n || p.id === n.id)) {
                removed = true;
                continue;
            }
            if (p)
                list.push(p);
        }

        if (removed)
            root.popups = list;

        var e = Object.assign({}, root.expireAt);
        delete e[n.id];
        root.expireAt = e;

        var rem = Object.assign({}, root.remainingMs);
        delete rem[n.id];
        root.remainingMs = rem;
    }

    function reap() {
        if (root.popups.length === 0)
            return;

        var now = Date.now();
        var e = root.expireAt;
        var keep = [];
        var changed = false;

        for (var i = 0; i < root.popups.length; i++) {
            var n = root.popups[i];
            if (!n) {
                changed = true;
                continue;
            }
            var due = e[n.id];
            if (due !== undefined && due <= now) {
                changed = true;
                continue;
            }
            keep.push(n);
        }

        if (!changed)
            return;

        var nextExp = Object.assign({}, e);
        var nextRem = Object.assign({}, root.remainingMs);
        var kept = {};
        for (var k = 0; k < keep.length; k++)
            kept[keep[k].id] = true;

        for (var id in nextExp) {
            if (!kept[id])
                delete nextExp[id];
        }
        for (var rid in nextRem) {
            if (!kept[rid])
                delete nextRem[rid];
        }

        root.expireAt = nextExp;
        root.remainingMs = nextRem;
        root.popups = keep;
    }

    function hold(n) {
        if (!n)
            return;

        var due = root.expireAt[n.id];

        // Persistent notification, or already held.
        if (due === undefined)
            return;

        var remaining = Math.max(0, due - Date.now());

        var e = Object.assign({}, root.expireAt);
        delete e[n.id];
        root.expireAt = e;

        var rem = Object.assign({}, root.remainingMs);
        rem[n.id] = remaining;
        root.remainingMs = rem;
    }

    function release(n) {
        if (!n)
            return;

        var live = false;
        for (var i = 0; i < root.popups.length; i++) {
            if (root.popups[i] && root.popups[i].id === n.id) {
                live = true;
                break;
            }
        }
        if (!live)
            return;

        // Nothing was paused (persistent notification or not held).
        if (root.remainingMs[n.id] === undefined)
            return;

        var remaining = Math.max(0, Number(root.remainingMs[n.id]) || 0);

        var rem = Object.assign({}, root.remainingMs);
        delete rem[n.id];
        root.remainingMs = rem;

        var e = Object.assign({}, root.expireAt);
        e[n.id] = Date.now() + remaining;
        root.expireAt = e;

        if (remaining === 0)
            root.reap();
    }

    // ── History / read state API ──────────────────────────────────────────

    function updateRead(key, read) {
        var changed = false;
        var out = [];

        for (var i = 0; i < root.history.length; i++) {
            var r = root.history[i];
            if (r.key === key && r.read !== read) {
                var copy = Object.assign({}, r);
                copy.read = read;
                out.push(copy);
                changed = true;
            } else {
                out.push(r);
            }
        }

        if (changed) {
            root.history = out;
            root.scheduleSave();
        }
    }

    function markRead(key) {
        root.updateRead(key, true);
    }

    function markUnread(key) {
        root.updateRead(key, false);
    }

    function toggleRead(key) {
        for (var i = 0; i < root.history.length; i++) {
            if (root.history[i].key === key) {
                root.updateRead(key, !root.history[i].read);
                return;
            }
        }
    }

    function markAllRead() {
        var changed = false;
        var out = [];

        for (var i = 0; i < root.history.length; i++) {
            var r = root.history[i];
            if (!r.read) {
                var copy = Object.assign({}, r);
                copy.read = true;
                out.push(copy);
                changed = true;
            } else {
                out.push(r);
            }
        }

        if (changed) {
            root.history = out;
            root.scheduleSave();
        }
    }

    function deleteRecord(key) {
        var out = [];
        var changed = false;

        for (var i = 0; i < root.history.length; i++) {
            if (root.history[i].key === key) {
                changed = true;
            } else {
                out.push(root.history[i]);
            }
        }

        if (changed) {
            root.history = out;
            root.scheduleSave();
        }
    }

    function remove(key) {
      var live = root.liveByKey[key] || null;
      var liveId = live ? live.id : null;
      root.deleteRecord(key);

      if (live) {
        root.removePopup(live);
        root.closeLiveSafely(liveId);
      }
    }

    function clearAll() {
      var lives = [];
      for (var key in root.liveByKey) {
        var live = root.liveByKey[key];
        if (live)
          lives.push(live);
      }

      root.history = [];
      root.popups = [];
      root.expireAt = ({});
      root.remainingMs = ({});
      root.arrivalMs = ({});
      root.pending = [];
      root.dirty = true;
      root.scheduleSave();

      for (var i = 0; i < lives.length; i++) {
        try {
          if (typeof lives[i].dismiss === "function")
            lives[i].dismiss();
        } catch (e) {
        }
      }

      root.liveByKey = ({});
      root.keyByLiveId = ({});
    }

    // ── Live action API ───────────────────────────────────────────────────

    function liveById(id) {
      if (id === undefined || id === null)
        return null;

      var key = root.keyByLiveId[id];
      if (!key)
        return null;

      return root.liveByKey[key] || null;
    }

    function keyForLive(n) {
      if (!n)
        return "";

      if (n.key)
        return String(n.key);

      var id = n.id;
      if (id === undefined || id === null)
        return "";

      return root.keyByLiveId[id] || "";
    }

    // Dismiss on the next tick, and only if the notification is still alive.
    // Some senders destroy the notification synchronously after an action.
    function closeLiveSafely(id) {
      if (id === undefined || id === null)
        return;

      Qt.callLater(function () {
          var key = root.keyByLiveId[id];
          if (!key)
          return;

          var live = root.liveByKey[key];
          if (!live)
          return;

          if (typeof live.dismiss === "function")
          live.dismiss();
          });
    }


    function defaultActionOf(n) {
        var actions = (n && n.actions) || [];
        for (var i = 0; i < actions.length; i++) {
            if (actions[i] && actions[i].identifier === "default")
                return actions[i];
        }
        return null;
    }

    function invokeAction(n, action) {
      if (!n || !action)
        return;

      var id = n.id;
      var key = root.keyForLive(n);
      if (key)
        root.markRead(key);

      var live = root.liveById(id);
      var identifier = action.identifier;
      var liveAction = null;

      if (live && identifier !== undefined) {
        var actions = live.actions || [];
        for (var i = 0; i < actions.length; i++) {
          if (actions[i] && actions[i].identifier === identifier) {
            liveAction = actions[i];
            break;
          }
        }
      }

      root.removePopup(n);

      if (liveAction && typeof liveAction.invoke === "function")
        liveAction.invoke();

      root.closeLiveSafely(id);
    }

    function activate(n) {
      if (!n)
        return;

      var id = n.id;
      var key = root.keyForLive(n);
      if (key)
        root.markRead(key);

      var live = root.liveById(id);
      var def = live ? root.defaultActionOf(live) : null;

      root.removePopup(n);

      if (def && typeof def.invoke === "function")
        def.invoke();

      root.closeLiveSafely(id);
    }

    // Toast close button: dismisses and removes from history.
    function dismiss(n) {
      if (!n)
        return;

      var id = n.id;
      var key = root.keyForLive(n);
      root.removePopup(n);
      if (key)
        root.deleteRecord(key);

      root.closeLiveSafely(id);
    }

    // Panel helpers: activate/read a stored record, and invoke an action while
    // its live notification is still available in this session.
    function activateRecord(key) {
        var live = root.liveByKey[key];
        if (live) {
            root.activate(live);
            return;
        }
        root.markRead(key);
    }

    function invokeRecordAction(key, identifier) {
        var live = root.liveByKey[key];
        if (!live) {
            root.markRead(key);
            return;
        }

        var actions = live.actions || [];
        for (var i = 0; i < actions.length; i++) {
            if (actions[i] && actions[i].identifier === identifier) {
                root.invokeAction(live, actions[i]);
                return;
            }
        }
        root.markRead(key);
    }

    Timer {
        interval: 100
        repeat: true
        running: root.popups.length > 0
        onTriggered: root.reap()
    }
}
