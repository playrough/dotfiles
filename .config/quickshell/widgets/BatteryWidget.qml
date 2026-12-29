import QtQuick
import Quickshell
import qs.services
import qs.components
import qs.theme

Item {
    id: rootMod

    property var bar: null

    // Battery data
    readonly property bool hasBattery: Battery.present
    readonly property int percent: Battery.pct
    readonly property real ratio: Battery.frac

    readonly property bool charging: Battery.charging
    readonly property bool full: Battery.full
    readonly property bool low: Battery.low

    readonly property string timeText: Battery.timeStr
    readonly property string statusText: Battery.stateLabel

    readonly property string tooltipText: timeText ? "%1 · %2% · %3".arg(statusText).arg(percent).arg(timeText) : "%1 · %2%".arg(statusText).arg(percent)

    function showTip() {
        if (!rootMod.tooltipText)
            return;
        var top = rootMod.mapToItem(null, rootMod.width / 2, 0);
        var bottom = rootMod.mapToItem(null, rootMod.width / 2, rootMod.height);
        Tooltip.request(rootMod, rootMod.tooltipText, top.x, top.y, bottom.y, rootMod.bar && rootMod.bar.screenName ? rootMod.bar.screenName : "");
    }

    onTooltipTextChanged: Tooltip.update(rootMod, rootMod.tooltipText)
    onVisibleChanged: if (!rootMod.visible)
        Tooltip.hide(rootMod)

    // Temporary hardcoded settings
    property bool modBattery: true
    property bool showPercent: true
    property bool ambientMotion: true

    property color battColor: Theme.accent
    property color boltColor: Theme.accent

    property string monoFont: "JetBrainsMono Nerd Font Mono"

    readonly property bool shown: hasBattery && modBattery

    readonly property real visualContentWidth: {
        let total = 0;
        let count = 0;
        for (let i = 0; i < row.children.length; i++) {
            const child = row.children[i];
            if (!child.visible)
                continue;
            let width = child.width;
            if (child.barVisualWidth !== undefined) {
                width = child.barVisualWidth;
            } else if (child.text !== undefined && child.contentWidth !== undefined) {
                width = child.contentWidth;
            }
            if (count > 0)
                total += row.spacing;
            total += Math.max(0, width);
            count++;
        }
        return total;
    }

    readonly property real visualInset: Math.max(0, (row.implicitWidth - rootMod.visualContentWidth) / 2)
    readonly property real hitX: rootMod.visualInset
    readonly property real hitWidth: Math.max(1, rootMod.visualContentWidth + 16)

    implicitWidth: shown ? row.implicitWidth + 16 : 0
    implicitHeight: 28

    visible: shown

    Rectangle {
        id: hoverBackdrop

        x: rootMod.hitX
        width: rootMod.hitWidth
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.topMargin: 1
        anchors.bottomMargin: 1
        radius: 7
        color: batteryMouse.containsMouse ? Qt.alpha(Theme.accent, 0.14) : "transparent"
        border.width: 1
        border.color: batteryMouse.containsMouse ? Qt.alpha(Theme.accent, 0.35) : "transparent"

        Behavior on color {
            ColorAnimation {
                duration: Theme.durHover
            }
        }

        Behavior on border.color {
            ColorAnimation {
                duration: Theme.durHover
            }
        }
    }

    Row {
        id: row
        x: 8 + rootMod.visualInset
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4

        // Battery icon
        Item {
            id: batt

            width: 21
            height: 12

            anchors.verticalCenter: parent.verticalCenter

            readonly property real ratio: rootMod.ratio

            // Low battery pulse. Stepped at ~15 fps instead of a 60 fps
            // animation so a low battery does not pin the render thread.
            property real pulse: 1.0
            property double pulseStart: Date.now()

            opacity: rootMod.low ? pulse : 1.0

            Timer {
                interval: 66
                repeat: true
                running: rootMod.visible && rootMod.low

                onRunningChanged: if (running)
                    batt.pulseStart = Date.now()
                else
                    batt.pulse = 1.0

                onTriggered: {
                    var t = (Date.now() - batt.pulseStart) / 1100 * Math.PI;
                    batt.pulse = 0.65 + 0.35 * Math.cos(t);
                }
            }

            // Battery body
            Rectangle {
                id: body

                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter

                width: 18
                height: 11

                radius: 2.5
                color: "transparent"

                border.width: 1.2
                border.color: rootMod.low ? Theme.urgent : rootMod.battColor

                // Charging background
                Rectangle {
                    visible: rootMod.charging

                    anchors.fill: parent
                    anchors.margins: 1.8

                    radius: 1.2

                    color: Qt.alpha(rootMod.battColor, 0.28)
                }

                // Battery fill
                Rectangle {
                    id: fill

                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.margins: 1.8

                    width: Math.max(batt.ratio > 0 ? 1.5 : 0, (parent.width - 3.6) * batt.ratio)

                    radius: 1.2
                    clip: true

                    color: rootMod.low ? Theme.urgent : rootMod.battColor

                    Behavior on width {
                        NumberAnimation {
                            duration: 350
                            easing.type: Easing.OutCubic
                        }
                    }

                    // Charging shimmer
                    Rectangle {
                        id: shimmer

                        visible: rootMod.visible && rootMod.charging && !rootMod.full && rootMod.ambientMotion

                        anchors.top: parent.top
                        anchors.bottom: parent.bottom

                        width: 6
                        radius: parent.radius

                        color: Qt.alpha(Theme.text, .4)

                        property real pos: 0

                        x: (parent.width + width) * pos - width

                        function advance(step) {
                            pos = pos >= 1 - step * 0.5 ? 0 : pos + step;
                        }

                        // Advance on the shared bar clock while media is
                        // playing so the shimmer costs no extra repaint.
                        Connections {
                            target: FrameClock

                            function onTick(now) {
                                if (shimmer.visible && Media.playing)
                                    shimmer.advance(0.05);
                            }
                        }

                        // When nothing is playing, step at ~9 fps only while
                        // the battery is actually charging and visible. A
                        // 60 fps infinite animation here kept the whole bar
                        // repainting permanently.
                        Timer {
                            interval: 110
                            repeat: true
                            running: rootMod.visible && rootMod.charging && !rootMod.full && rootMod.ambientMotion && !Media.playing

                            onTriggered: shimmer.advance(0.1)

                            onRunningChanged: if (!running)
                                shimmer.pos = 0
                        }
                    }
                }

                // Charging bolt
                Canvas {
                    id: bolt

                    visible: rootMod.charging || rootMod.full

                    // Anchored to the horizontal center of the battery body, at its top edge
                    anchors.horizontalCenter: body.horizontalCenter
                    anchors.top: body.top
                    anchors.topMargin: -4

                    // Canvas size large enough for the bolt + border, scaled to body 18x11
                    width: 18
                    height: 16

                    property color boltColor: rootMod.boltColor

                    onBoltColorChanged: requestPaint()

                    onPaint: {
                        var ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);

                        var w = width;
                        var h = height;

                        function boltPath() {
                            ctx.beginPath();
                            ctx.moveTo(w * 0.56, 0);
                            ctx.lineTo(w * 0.26, h * 0.58);
                            ctx.lineTo(w * 0.46, h * 0.58);
                            ctx.lineTo(w * 0.40, h);
                            ctx.lineTo(w * 0.74, h * 0.42);
                            ctx.lineTo(w * 0.56, h * 0.42);
                            ctx.closePath();
                        }

                        // 1. Outer border in background color (creates a gap around the bolt)
                        boltPath();
                        ctx.lineWidth = 2.0;
                        ctx.strokeStyle = Qt.alpha(Theme.bg, .5);
                        ctx.lineJoin = "round";
                        ctx.lineCap = "round";
                        ctx.stroke();

                        // 2. Bolt interior in accent color
                        boltPath();
                        ctx.fillStyle = bolt.boltColor;
                        ctx.fill();
                    }

                    Component.onCompleted: requestPaint()
                }
            }

            // Battery terminal
            Rectangle {
                anchors.left: body.right
                anchors.leftMargin: -0.5
                anchors.verticalCenter: parent.verticalCenter

                width: 2.5
                height: 7

                radius: 1.2

                color: rootMod.low ? Theme.urgent : rootMod.battColor
            }
        }

        // Battery percentage
        BarTextSlot {
            id: percentText
            visible: rootMod.showPercent
            sampleText: "100%"
            text: rootMod.percent + "%"
            color: rootMod.battColor
            pixelSize: 14
            colorDuration: 200
        }
    }

    MouseArea {
        id: batteryMouse
        x: rootMod.hitX
        width: rootMod.hitWidth
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton

        onEntered: rootMod.showTip()
        onExited: Tooltip.hide(rootMod)
        onPressed: Tooltip.hide(rootMod)
        onClicked: {
            Tooltip.hide(rootMod);
            if (rootMod.bar)
                rootMod.bar.togglePanel("battery", rootMod);
        }
    }
}
