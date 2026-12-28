import QtQuick
import qs.theme
import qs.components

Item {
    id: root

    property string kind: "volume"
    property int percent: 0
    property bool muted: false
    property bool active: false
    property string title: ""
    property string subtitle: ""
    property string iconName: ""

    readonly property bool progressKind: kind === "volume" || kind === "mic" || kind === "brightness" || kind === "kbd-brightness"
    readonly property bool statusKind: kind === "wifi" || kind === "bluetooth" || kind === "dnd" || kind === "capslock" || kind === "numlock" || kind === "power-profile"
    readonly property bool mediaKind: kind === "now-playing"
    readonly property bool inputMethodKind: kind === "input-method"

    readonly property bool silenced: (kind === "volume" || kind === "mic") && muted
    readonly property bool dimmed: root.silenced || (kind === "kbd-brightness" && percent <= 0)
    readonly property real frac: root.silenced ? 0 : Math.max(0, Math.min(1, percent / 100))

    readonly property string icon: {
        if (kind === "brightness")
            return percent >= 66 ? "brightness_high" : (percent >= 33 ? "brightness_medium" : "brightness_low");

        if (kind === "kbd-brightness") {
            if (percent <= 0)
                return "backlight_high_off";
            return percent >= 67 ? "backlight_high" : "backlight_low";
        }

        if (kind === "mic")
            return root.silenced || percent <= 0 ? "mic_off" : "mic";

        if (kind === "wifi")
            return active ? "wifi" : "wifi_off";

        if (kind === "bluetooth")
            return active ? "bluetooth" : "bluetooth_disabled";

        if (kind === "dnd")
            return active ? "do_not_disturb_on" : "notifications_active";

        if (kind === "capslock")
            return "keyboard_capslock";

        if (kind === "numlock")
            return "keyboard";

        if (kind === "power-profile")
            return iconName.length > 0 ? iconName : "balance";

        if (kind === "now-playing")
            return "music_note";

        if (kind === "input-method")
            return iconName.length > 0 ? iconName : "translate";

        return root.silenced || percent <= 0 ? "volume_off" : (percent < 34 ? "volume_mute" : (percent < 67 ? "volume_down" : "volume_up"));
    }

    readonly property string statusTitle: {
        if (kind === "wifi")
            return "Wi-Fi";
        if (kind === "bluetooth")
            return "Bluetooth";
        if (kind === "dnd")
            return "Do Not Disturb";
        if (kind === "capslock")
            return "Caps Lock";
        if (kind === "numlock")
            return "Num Lock";
        if (kind === "power-profile")
            return "Power profile";
        return "";
    }

    readonly property string statusValue: {
        if (kind === "power-profile")
            return subtitle;
        return active ? "On" : "Off";
    }

    readonly property bool statusActive: kind === "power-profile" ? true : active

    implicitWidth: root.mediaKind ? 300 : (root.inputMethodKind ? 280 : 240)
    implicitHeight: 44

    // ── volume / mic / brightness / keyboard backlight ──────────────
    IconText {
        id: symbol
        visible: root.progressKind
        anchors.left: parent.left
        anchors.leftMargin: 4
        anchors.verticalCenter: parent.verticalCenter
        text: root.icon
        font.pixelSize: 22
        color: root.dimmed ? Theme.muted : Theme.accent
    }

    Rectangle {
        id: trough
        visible: root.progressKind
        anchors.left: symbol.right
        anchors.leftMargin: 12
        anchors.right: valueLabel.left
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        height: 8
        radius: height / 2
        color: Qt.alpha(Theme.accent, .14)

        Rectangle {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: parent.width * root.frac
            radius: height / 2
            color: root.silenced ? Theme.muted : Theme.accent
            visible: width > 0

            Behavior on width {
                NumberAnimation {
                    duration: 140
                    easing.type: Easing.OutCubic
                }
            }
        }
    }

    Text {
        id: valueLabel
        visible: root.progressKind
        anchors.right: parent.right
        anchors.rightMargin: 4
        anchors.verticalCenter: parent.verticalCenter
        width: 32
        horizontalAlignment: Text.AlignRight
        text: root.percent + "%"
        color: root.dimmed ? Theme.muted : Theme.textSoft
        font.family: Theme.mono
        font.pixelSize: 14
        font.letterSpacing: 0.5
        renderType: Text.NativeRendering
    }

    // ── toggles / power profile / lock keys ─────────────────────────
    IconText {
        id: statusIcon
        visible: root.statusKind
        anchors.left: parent.left
        anchors.leftMargin: 4
        anchors.verticalCenter: parent.verticalCenter
        text: root.icon
        font.pixelSize: 22
        color: root.statusActive ? Theme.accent : Theme.muted
    }

    Text {
        id: statusTitle
        visible: root.statusKind
        anchors.left: statusIcon.right
        anchors.leftMargin: 12
        anchors.right: statusValue.left
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        text: root.statusTitle
        color: Theme.textSoft
        font.family: Theme.mono
        font.pixelSize: 13
        font.weight: Font.Medium
        elide: Text.ElideRight
        renderType: Text.NativeRendering
    }

    Text {
        id: statusValue
        visible: root.statusKind
        anchors.right: parent.right
        anchors.rightMargin: 4
        anchors.verticalCenter: parent.verticalCenter
        text: root.statusValue
        color: root.statusActive ? Theme.accent : Theme.muted
        font.family: Theme.mono
        font.pixelSize: 12
        font.weight: Font.Medium
        renderType: Text.NativeRendering
    }

    // ── now playing ─────────────────────────────────────────────────
    IconText {
        id: mediaIcon
        visible: root.mediaKind
        anchors.left: parent.left
        anchors.leftMargin: 4
        anchors.verticalCenter: parent.verticalCenter
        text: "music_note"
        font.pixelSize: 22
        color: Theme.accent
    }

    Column {
        visible: root.mediaKind
        anchors.left: mediaIcon.right
        anchors.leftMargin: 12
        anchors.right: parent.right
        anchors.rightMargin: 4
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1

        Text {
            width: parent.width
            text: root.title
            color: Theme.textSoft
            font.family: Theme.mono
            font.pixelSize: 13
            font.weight: Font.Medium
            elide: Text.ElideRight
            renderType: Text.NativeRendering
        }

        Text {
            width: parent.width
            visible: text.length > 0
            text: root.subtitle
            color: Theme.subtextSoft
            font.family: Theme.mono
            font.pixelSize: 10
            elide: Text.ElideRight
            renderType: Text.NativeRendering
        }
    }

    // ── input method ────────────────────────────────────────────────
    IconText {
        id: inputMethodIcon
        visible: root.inputMethodKind
        anchors.left: parent.left
        anchors.leftMargin: 4
        anchors.verticalCenter: parent.verticalCenter
        text: root.icon
        font.pixelSize: 22
        color: Theme.accent
    }

    Column {
        visible: root.inputMethodKind
        anchors.left: inputMethodIcon.right
        anchors.leftMargin: 12
        anchors.right: parent.right
        anchors.rightMargin: 4
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1

        Text {
            width: parent.width
            text: root.title
            color: Theme.textSoft
            font.family: Theme.mono
            font.pixelSize: 13
            font.weight: Font.Medium
            elide: Text.ElideRight
            renderType: Text.NativeRendering
        }

        Text {
            width: parent.width
            text: root.subtitle
            color: Theme.subtextSoft
            font.family: Theme.mono
            font.pixelSize: 10
            elide: Text.ElideRight
            renderType: Text.NativeRendering
        }
    }
}
