import QtQuick
import qs.services
import qs.components
import qs.theme

Column {
    id: root

    property bool showHeader: true
    property string headerText: "MODE"
    property int currentIndex: 0
    property bool keyboardActive: false
    signal picked(string key)

    width: parent ? parent.width : 240
    spacing: 4

    function syncCurrent() {
        var list = Power.profiles;
        for (var i = 0; i < list.length; i++) {
            if (list[i].key === Power.profile) {
                root.currentIndex = i;
                return;
            }
        }
        root.currentIndex = 0;
    }

    function moveSelection(delta) {
        var n = Power.profiles.length;
        if (n === 0)
            return;
        var cur = root.currentIndex;
        if (cur < 0 || cur >= n) {
            root.syncCurrent();
            cur = root.currentIndex;
        }
        root.currentIndex = (cur + delta + n) % n;
        root.keyboardActive = true;
    }

    function activateCurrent() {
        var list = Power.profiles;
        if (list.length === 0)
            return;
        var idx = root.currentIndex;
        if (idx < 0 || idx >= list.length)
            idx = 0;
        var profile = list[idx];
        if (!profile || !Power.isAvailable(profile.key))
            return;
        Power.setProfile(profile.key);
        root.picked(profile.key);
    }

    Text {
        visible: root.showHeader
        text: root.headerText
        color: Theme.subtext
        font.family: Theme.mono
        font.pixelSize: 10
        font.letterSpacing: 1
        renderType: Text.NativeRendering
    }

    Repeater {
        model: Power.profiles

        delegate: Rectangle {
            id: modeTile
            required property var modelData
            required property int index

            readonly property bool active: Power.profile === modelData.key
            readonly property bool modeAvailable: Power.isAvailable(modelData.key)
            readonly property bool focused: root.keyboardActive && root.currentIndex === modeTile.index
            readonly property bool hovered: (modeArea.containsMouse || modeTile.focused) && modeTile.modeAvailable

            width: root.width
            height: 34
            radius: 6
            color: modeTile.active ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14) : (modeTile.hovered ? Qt.alpha(Theme.surfaceHigh, .5) : Qt.alpha(Theme.surface, .5))
            border.width: 1
            border.color: modeTile.focused ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.8) : ((modeTile.active || modeTile.hovered) ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.45) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14))
            opacity: modeTile.modeAvailable ? 1 : 0.45

            Behavior on color {
                ColorAnimation {
                    duration: Theme.durHover
                }
            }

            Row {
                anchors.left: parent.left
                anchors.leftMargin: 10
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8

                IconText {
                    text: modeTile.modelData.icon
                    font.pixelSize: 17
                    fill: modeTile.active ? 1 : 0
                    color: (modeTile.active || modeTile.hovered) ? Theme.accent : Theme.subtext
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: modeTile.modelData.label
                    color: (modeTile.active || modeTile.hovered) ? Theme.accent : Theme.text
                    font.family: Theme.mono
                    font.pixelSize: 13
                    font.weight: modeTile.active ? Font.Medium : Font.Normal
                    renderType: Text.NativeRendering
                }
            }

            IconText {
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                visible: modeTile.active
                text: "check"
                font.pixelSize: 16
                color: Theme.accent
            }

            Text {
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                visible: !modeTile.modeAvailable
                text: "N/A"
                color: Theme.subtext
                font.family: Theme.mono
                font.pixelSize: 10
                renderType: Text.NativeRendering
            }

            MouseArea {
                id: modeArea
                anchors.fill: parent
                enabled: modeTile.modeAvailable
                hoverEnabled: true
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: {
                    root.currentIndex = modeTile.index;
                    root.keyboardActive = true;
                    Power.setProfile(modeTile.modelData.key);
                    root.picked(modeTile.modelData.key);
                }
            }
        }
    }
}
