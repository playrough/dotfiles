pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Session actions for the logout menu and lockscreen power controls.
Singleton {
    id: root

    property bool busy: false
    property string actionName: ""
    property string lastError: ""

    readonly property string userName: String(Quickshell.env("USER") || "")

    function clearError() {
        if (root.lastError.length > 0)
            root.lastError = "";
    }

    function runAction(kind) {
        if (root.busy)
            return false;

        var cmd = [];
        var label = kind;

        if (kind === "logout") {
            var sid = String(Quickshell.env("XDG_SESSION_ID") || "").trim();
            var user = root.userName.trim();

            if (sid.length > 0) {
                cmd = ["loginctl", "terminate-session", sid];
            } else if (user.length > 0) {
                cmd = ["loginctl", "terminate-user", user];
            } else {
                return false;
            }
            label = "Log out";
        } else if (kind === "suspend") {
            cmd = ["systemctl", "suspend"];
            label = "Suspend";
            Lock.lock();
        } else if (kind === "restart") {
            cmd = ["systemctl", "reboot"];
            label = "Restart";
        } else if (kind === "shutdown") {
            cmd = ["systemctl", "poweroff"];
            label = "Shut down";
        } else {
            return false;
        }

        root.lastError = "";
        root.actionName = label;
        root.busy = true;

        actionProc.command = cmd;
        actionProc.running = false;
        actionProc.running = true;
        return true;
    }

    Process {
        id: actionProc

        stderr: StdioCollector {
            id: errOut
            waitForEnd: true
        }

        onExited: function (exitCode, exitStatus) {
            root.busy = false;
            if (exitCode !== 0) {
                var detail = String(errOut.text || "").trim().split("\n")[0];
                root.lastError = root.actionName + " failed" + (detail.length > 0 ? ": " + detail : " (exit " + exitCode + ")");
            }
            root.actionName = "";
        }
    }
}
