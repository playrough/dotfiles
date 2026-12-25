pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property var workspaces: []

    readonly property string focusedScreenName: {
        for (let i = 0; i < workspaces.length; i++) {
            const w = workspaces[i];
            if (w.focused === true && w.output)
                return w.output;
        }
        for (let i = 0; i < workspaces.length; i++) {
            const w = workspaces[i];
            if (w.active === true && w.output)
                return w.output;
        }
        return "";
    }

    function activeWorkspace() {
        for (var i = 0; i < workspaces.length; i++) {
            let w = workspaces[i];
            if (w.active) {
                return w.index;
            }
        }
        return 0;
    }

    function isOccupied(index) {
        return workspaces.some(w => w.index === index && w.occupied);
    }

    function workspacesFor(screenName) {
        return workspaces.filter(w => w.output === screenName);
    }

    function activeWorkspaceFor(screenName) {
        const w = workspaces.find(w => w.active && w.output === screenName);
        return w ? w.index : 0;
    }

    function isOccupiedFor(screenName, id) {
        for (let i = 0; i < workspaces.length; i++) {
            const w = workspaces[i];
            if (w.index !== id)
                continue;
            if (screenName !== "" && w.output !== screenName)
                continue;
            return w.occupied;
        }
        return false;
    }

    function dotsFor(screenName) {
        const out = [];
        for (let i = 0; i < workspaces.length; i++) {
            const w = workspaces[i];
            if (screenName !== "" && w.output !== screenName)
                continue;
            out.push({
                id: w.index,
                name: w.name,
                occupied: w.occupied,
                urgent: w.urgent === true
            });
        }
        out.sort((a, b) => a.id - b.id);
        return out;
    }

    function activeIdFor(screenName) {
        for (let i = 0; i < workspaces.length; i++) {
            const w = workspaces[i];
            if (w.output === screenName && w.active)
                return w.index;
        }
        return 0;
    }

    // ---- Action ----
    function focusWorkspace(n, screenName) {
        const hasScreen = screenName !== undefined && screenName !== null && screenName !== "";

        if (typeof n === "number") {
            const args = ["umbriel", "msg", "workspace-switch", "--index", String(n)];
            if (hasScreen) {
                args.push("--output", String(screenName));
            }
            Quickshell.execDetached(args);
            return;
        }

        // Named workspace selectors do not accept --output; names are global.
        Quickshell.execDetached(["umbriel", "msg", "workspace-switch", String(n)]);
    }

    function focusWorkspaceRelative(dir) {
        Quickshell.execDetached(["umbriel", "msg", dir < 0 ? "workspace-previous" : "workspace-next"]);
    }

    function logout() {
        Quickshell.execDetached(["umbriel", "msg", "session-quit", "skip-confirmation"]);
    }

    Process {
        id: eventProc
        command: ["umbriel", "subscribe", "workspaces"]
        running: true

        stdout: SplitParser {
            onRead: line => {
                const msg = JSON.parse(line);
                if (msg.event === "workspaces") {
                    root.workspaces = msg.data;
                }
            }
        }
    }
}
