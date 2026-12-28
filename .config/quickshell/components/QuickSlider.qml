import QtQuick
import qs.theme

// Draggable slider using QuickShellUA's knob visuals and motion.
// The translucent accent track stays native to nshell panels.
Item {
    id: root

    // "audio" (volume), "brightness" (slightly larger) or "seek" (media bar).
    property string variant: "audio"

    // External normalized value, 0..1. While dragging the local dragValue is
    // shown so the knob stays under the pointer even if external updates lag.
    property real value: 0
    property bool dimmed: false
    property bool focused: false
    property bool showKnob: true

    // Track styling follows nshell's existing translucent accent tracks.
    property color trackColor: Qt.alpha(Theme.accent, 0.14)
    property color trackBorderColor: Qt.alpha(Theme.accent, 0.14)
    property color focusBorderColor: Qt.alpha(Theme.accent, 0.14)
    property real trackHeight: variant === "seek" ? 4 : 8

    signal moved(real fraction)
    signal wheeled(int direction)

    readonly property color accentHover: Qt.tint(Theme.accent, Qt.rgba(1, 1, 1, 0.35))
    readonly property real knobBaseSize: variant === "brightness" ? 14 : (variant === "seek" ? 10 : 14)
    readonly property real knobActiveSize: variant === "brightness" ? 18 : (variant === "seek" ? 14 : 16)
    readonly property real knobDiameter: knobActive ? knobActiveSize : knobBaseSize
    readonly property bool knobHighlight: root.dragging || root.hovered || root.focused
    readonly property color knobStroke: root.dimmed ? Qt.alpha(Theme.accent, 0.45) : (root.knobHighlight ? root.accentHover : Theme.accent)
    readonly property color knobGlow: Qt.alpha(Theme.accent, root.dragging ? 0.30 : (root.focused ? 0.24 : 0.18))

    property bool dragging: false
    property real dragValue: 0
    readonly property real shownValue: Math.max(0, Math.min(1, root.dragging ? root.dragValue : root.value))
    readonly property bool hovered: mouse.containsMouse
    readonly property bool knobActive: root.dragging || (root.variant !== "seek" && root.hovered)

    implicitWidth: 120
    implicitHeight: knobActiveSize

    function fractionAt(mx) {
        if (root.width <= 0)
            return 0;
        return Math.max(0, Math.min(1, mx / root.width));
    }

    Rectangle {
        id: track

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        height: root.trackHeight
        radius: height / 2
        color: root.trackColor
        border.width: 1
        border.color: root.focused ? root.focusBorderColor : root.trackBorderColor

        Behavior on border.color {
            ColorAnimation {
                duration: Theme.durHover
            }
        }

        Rectangle {
            width: track.width * root.shownValue
            height: parent.height
            radius: parent.radius
            color: root.dimmed ? Qt.alpha(Theme.accent, .2) : (root.variant === "seek" && root.dragging ? root.accentHover : Theme.accent)

            Behavior on color {
                ColorAnimation {
                    duration: Theme.durHover
                }
            }
        }

        Rectangle {
            id: knobGlow

            visible: root.showKnob
            width: knob.width + 12
            height: width
            radius: width / 2
            x: knob.x - 6
            anchors.verticalCenter: parent.verticalCenter
            color: root.knobGlow
            opacity: root.knobHighlight && !root.dimmed ? 1 : 0

            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.durHover
                    easing.type: Theme.easeOut
                }
            }

            Behavior on color {
                ColorAnimation {
                    duration: Theme.durHover
                }
            }
        }

        Rectangle {
            id: knobRim

            visible: root.showKnob
            width: knob.width + 4
            height: width
            radius: width / 2
            x: knob.x - 2
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.bg
        }

        Rectangle {
            id: knob

            visible: root.showKnob
            width: root.knobDiameter
            height: root.knobDiameter
            radius: width / 2
            x: root.shownValue * (track.width - width)
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.bg
            border.width: 2
            border.color: root.knobStroke

            Behavior on width {
                NumberAnimation {
                    duration: Theme.durHover
                }
            }

            Behavior on height {
                NumberAnimation {
                    duration: Theme.durHover
                }
            }

            Behavior on border.color {
                ColorAnimation {
                    duration: Theme.durHover
                }
            }
        }
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        enabled: root.enabled
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        preventStealing: true

        onPressed: function (m) {
            root.dragging = true;
            root.dragValue = root.fractionAt(m.x);
            root.moved(root.dragValue);
        }

        onPositionChanged: function (m) {
            if (!root.dragging || !pressed)
                return;
            root.dragValue = root.fractionAt(m.x);
            root.moved(root.dragValue);
        }

        onReleased: root.dragging = false
        onCanceled: root.dragging = false

        onWheel: function (w) {
            root.wheeled(w.angleDelta.y > 0 ? 1 : -1);
            w.accepted = true;
        }
    }
}
