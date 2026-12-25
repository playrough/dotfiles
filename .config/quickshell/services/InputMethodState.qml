pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.SystemTray

// Tracks the current input method through Fcitx5's StatusNotifierItem.
// Quickshell already hosts the StatusNotifierWatcher, so Fcitx publishes
// property updates over D-Bus when switching input methods; no polling needed.
Singleton {
    id: root

    property bool ready: false

    // Fcitx5 registers as "Fcitx". Re-resolve whenever the tray model changes.
    readonly property var fcitxItem: {
        var items = SystemTray.items.values || [];
        for (var i = 0; i < items.length; i++) {
            var item = items[i];
            if (item && String(item.id || "") === "Fcitx")
                return item;
        }
        return null;
    }

    readonly property string rawLabel: {
        var item = fcitxItem;
        if (!item)
            return "";

        var title = String(item.tooltipTitle || "").trim();
        if (title.length > 0)
            return title;

        var description = String(item.tooltipDescription || "").trim();
        if (description.length > 0)
            return description;

        return "";
    }

    readonly property string label: {
        var text = rawLabel;
        var prefix = "Keyboard - ";
        if (text.indexOf(prefix) === 0)
            text = text.slice(prefix.length).trim();
        return text;
    }

    function symbolFor(raw) {
        if (String(raw || "").toLowerCase().indexOf("keyboard") !== -1)
            return "keyboard";
        return "translate";
    }

    readonly property string symbol: symbolFor(rawLabel)

    readonly property bool available: label.length > 0

    onLabelChanged: {
        if (root.label.length === 0) {
            root.ready = false;
            return;
        }

        if (!root.ready) {
            root.ready = true;
            return;
        }

        root.switched(root.label, root.symbolFor(root.rawLabel));
    }

    signal switched(string label, string symbol)
}
