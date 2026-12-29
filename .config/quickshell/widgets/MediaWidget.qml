import QtQuick
import qs.services
import qs.components
import qs.theme

BarWidget {
    id: root

    readonly property var player: Media.player
    readonly property bool hasPlayer: Media.active
    readonly property real titleMaxWidth: 150

    padding: 8
    contentSpacing: 5
    tip: Media.tooltipText

    onActivated: if (root.bar)
        root.bar.togglePanel("media", root)
    onSecondaryActivated: Media.toggle()

    function dim(c, a) {
        return Qt.alpha(c, a);
    }

    // Idle: no active player.
    IconText {
        visible: !root.hasPlayer
        text: "music_note"
        font.pixelSize: 18
        color: root.dim(root.contentColor, 0.45)
    }

    // Previous
    IconText {
        visible: root.hasPlayer
        text: "skip_previous"
        font.pixelSize: 16
        fill: 0
        color: root.player && root.player.canGoPrevious ? root.contentColor : root.dim(root.contentColor, 0.22)

        MouseArea {
            anchors.fill: parent
            anchors.topMargin: -4
            anchors.bottomMargin: -4
            anchors.leftMargin: -2
            anchors.rightMargin: -2
            cursorShape: Qt.PointingHandCursor
            onClicked: Media.previous()
        }
    }

    // Play / pause
    IconText {
        visible: root.hasPlayer
        text: Media.playing ? "pause" : "play_arrow"
        font.pixelSize: 20
        fill: 0
        color: root.contentColor

        MouseArea {
            anchors.fill: parent
            anchors.topMargin: -4
            anchors.bottomMargin: -4
            anchors.leftMargin: -2
            anchors.rightMargin: -2
            cursorShape: Qt.PointingHandCursor
            onClicked: Media.toggle()
        }
    }

    // Next
    IconText {
        visible: root.hasPlayer
        text: "skip_next"
        font.pixelSize: 16
        fill: 0
        color: root.player && root.player.canGoNext ? root.contentColor : root.dim(root.contentColor, 0.22)

        MouseArea {
            anchors.fill: parent
            anchors.topMargin: -4
            anchors.bottomMargin: -4
            anchors.leftMargin: -2
            anchors.rightMargin: -2
            cursorShape: Qt.PointingHandCursor
            onClicked: Media.next()
        }
    }

    // Title: natural width capped at 150px, scrolls only while playing.
    Item {
        id: titleClip
        visible: root.hasPlayer && Media.trackLabel.length > 0
        readonly property real targetWidth: visible ? Math.min(Math.ceil(titleText.implicitWidth), root.titleMaxWidth) : 0

        width: targetWidth
        height: 18
        anchors.verticalCenter: parent.verticalCenter
        clip: true

        Behavior on width {
            NumberAnimation {
                duration: 180
                easing.type: Easing.OutCubic
            }
        }

        // Marquee scroll shares the ~20 fps FrameClock tick with the cava
        // bars. The old 60 fps animation repainted the whole bar every frame.
        property int marqueePhase: 0
        property double marqueeStart: 0
        property real marqueeDistance: 0
        property real marqueeDuration: 0
        property bool marqueeActive: false

        function resetMarquee() {
            titleText.x = 0;
            marqueePhase = 0;
            marqueeStart = Date.now();
        }

        function stepMarquee(now) {
            if (marqueePhase === 0) {
                if (now - marqueeStart < 1600)
                    return;
                marqueeDistance = titleText.implicitWidth - titleClip.width + 6;
                marqueeDuration = Math.max(100, marqueeDistance * 20);
                marqueePhase = 1;
                marqueeStart = now;
                titleText.x = 0;
            } else if (marqueePhase === 1) {
                var p = Math.min(1, (now - marqueeStart) / marqueeDuration);
                titleText.x = -marqueeDistance * p;
                if (p >= 1) {
                    marqueePhase = 2;
                    marqueeStart = now;
                }
            } else if (now - marqueeStart >= 700) {
                titleText.x = 0;
                marqueePhase = 0;
                marqueeStart = now;
            }
        }

        Text {
            id: titleText
            anchors.verticalCenter: parent.verticalCenter
            text: Media.trackLabel
            color: root.contentColor
            font.family: Theme.mono
            font.pixelSize: 12
            font.letterSpacing: 0.5
            renderType: Text.NativeRendering
            onTextChanged: {
                x = 0;
                titleClip.resetMarquee();
            }
        }

        Connections {
            target: FrameClock

            function onTick(now) {
                var wanted = root.visible && root.hasPlayer && Media.playing && titleText.implicitWidth > titleClip.width;

                if (!wanted) {
                    if (titleClip.marqueeActive) {
                        titleClip.marqueeActive = false;
                        titleClip.resetMarquee();
                    }
                    return;
                }

                if (!titleClip.marqueeActive) {
                    titleClip.marqueeActive = true;
                    titleClip.resetMarquee();
                }

                titleClip.stepMarquee(now);
            }
        }
    }
}
