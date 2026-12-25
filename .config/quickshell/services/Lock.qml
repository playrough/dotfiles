pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Pam

// Session lock state and PAM authentication.
// The actual lock surface lives in modules/lock/LockSurface.qml and is owned by
// the WlSessionLock declared in shell.qml.
Singleton {
    id: root

    property bool locked: false
    property bool secure: false
    property bool authenticating: false
    property bool success: false
    property string error: ""
    property int errorNonce: 0

    // Held only while PAM is asking for the password prompt; cleared as soon as
    // it has been handed to pam.respond(). Never persisted or logged.
    property string pendingSecret: ""

    readonly property string userName: String(Quickshell.env("USER") || "")

    function resetAuth() {
        if (pam.active)
            pam.abort();
        root.authenticating = false;
        root.pendingSecret = "";
    }

    function lock() {
        if (root.locked)
            return;
        root.resetAuth();
        root.success = false;
        root.error = "";
        root.locked = true;
    }

    function unlock() {
        root.resetAuth();
        root.success = false;
        root.error = "";
        root.locked = false;
    }

    function clearError() {
        if (root.error.length > 0)
            root.error = "";
    }

    function fail(message) {
        root.error = message;
        root.errorNonce++;
    }

    function submit(password) {
        if (root.authenticating || root.success)
            return false;

        var pw = String(password || "");
        if (pw.length === 0) {
            root.fail("Enter your password");
            return false;
        }

        root.error = "";
        root.authenticating = true;
        root.pendingSecret = pw;

        if (pam.active)
            pam.abort();
        if (!pam.start()) {
            root.authenticating = false;
            root.pendingSecret = "";
            root.fail("Unable to start authentication");
            return false;
        }
        return true;
    }

    PamContext {
        id: pam
        configDirectory: Quickshell.shellPath("pam")
        config: "nshell-lock.conf"
        user: root.userName

        onPamMessage: {
            if (!pam.responseRequired)
                return;
            var secret = root.pendingSecret;
            root.pendingSecret = "";
            pam.respond(secret);
        }

        onCompleted: function (result) {
            root.authenticating = false;
            root.pendingSecret = "";

            if (result === PamResult.Success) {
                root.error = "";
                root.success = true;
                releaseTimer.restart();
                return;
            }

            if (result === PamResult.MaxTries)
                root.fail("Too many attempts");
            else if (result === PamResult.Error)
                root.fail("Authentication error");
            else
                root.fail("Incorrect password");
        }

        onError: function (error) {
            root.authenticating = false;
            root.pendingSecret = "";
            root.fail("Authentication unavailable");
        }
    }

    // Lets the lock surface play a short fade before releasing the session lock.
    Timer {
        id: releaseTimer
        interval: 180
        repeat: false
        onTriggered: {
            root.locked = false;
            root.success = false;
        }
    }
}
