pragma Singleton

import QtQuick
import Quickshell

Singleton {
    id: root

    property bool shown: false
    property string kind: "volume"   // volume | mic | brightness | kbd-brightness |
                                      // wifi | bluetooth | dnd | capslock | numlock |
                                      // power-profile | now-playing | input-method
    property int percent: 0
    property bool muted: false
    property bool active: false
    property string title: ""
    property string subtitle: ""
    property string iconName: ""

    function clamp(value) {
        return Math.max(0, Math.min(100, Math.round(Number(value) || 0)));
    }

    function clearDetails() {
        root.active = false;
        root.title = "";
        root.subtitle = "";
        root.iconName = "";
    }

    function showVolume(value, isMuted) {
        kind = "volume";
        percent = clamp(value);
        muted = isMuted === true;
        clearDetails();
        show();
    }

    function showMicVolume(value, isMuted) {
        kind = "mic";
        percent = clamp(value);
        muted = isMuted === true;
        clearDetails();
        show();
    }

    function showBrightness(value) {
        kind = "brightness";
        percent = clamp(value);
        muted = false;
        clearDetails();
        show();
    }

    function showKeyboardBrightness(value) {
        kind = "kbd-brightness";
        percent = clamp(value);
        muted = false;
        clearDetails();
        show();
    }

    function showToggle(toggleKind, on) {
        kind = toggleKind;
        percent = 0;
        muted = false;
        clearDetails();
        active = on === true;
        show();
    }

    function showPowerProfile(label, icon) {
        kind = "power-profile";
        percent = 0;
        muted = false;
        clearDetails();
        active = true;
        subtitle = String(label || "");
        iconName = String(icon || "");
        show();
    }

    function showNowPlaying(trackTitle, trackArtist) {
        kind = "now-playing";
        percent = 0;
        muted = false;
        clearDetails();
        active = true;
        title = String(trackTitle || "Unknown track");
        subtitle = String(trackArtist || "");
        show(3200);
    }

    function showInputMethod(label, glyph) {
        kind = "input-method";
        percent = 0;
        muted = false;
        clearDetails();
        active = true;
        title = String(label || "Input method");
        subtitle = "Input method";
        iconName = String(glyph || "translate");
        show();
    }

    function show(duration) {
        var ms = Number(duration);
        hideTimer.interval = isFinite(ms) && ms > 0 ? ms : 1400;
        shown = true;
        hideTimer.restart();
    }

    function hide() {
        shown = false;
        hideTimer.stop();
    }

    Timer {
        id: hideTimer
        interval: 1400
        repeat: false
        onTriggered: root.shown = false
    }
}
