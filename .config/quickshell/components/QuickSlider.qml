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
    property color focusBorderColor: Qt.alpha(Theme.accent, 0.65)
    property real trackHeight: variant === "seek" ? 4 : 8

    signal moved(real fraction)
    signal wheeled(int direction)

    readonly property color accentHover: Qt.tint(Theme.accent, Qt.rgba(1, 1, 1, 0.35))
    readonly property real knobBaseSize: variant === "brightness" ? 14 : (variant === "seek" ? 10 : 12)
    readonly property real knobActiveSize: variant === "brightness" ? 18 : (variant === "seek" ? 14 : 16)
    readonly property real knobDiameter: knobActive ? knobActiveSize : knobBaseSize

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
        border.width: root.variant === "seek" ? 0 : 1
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
            color: root.dimmed
                ? Theme.muted
                : (root.variant === "seek" && root.dragging ? root.accentHover : Theme.accent)

            Behavior on color {
                ColorAnimation {
                    duration: Theme.durHover
                }
            }
        }

        Rectangle {
            id: knob

            visible: root.showKnob
            width: root.knobDiameter
            height: root.knobDiameter
            radius: width / 2
            x: root.shownValue * (track.width - width)
            anchors.verticalCenter: parent.verticalCenter
            color: root.dimmed
                ? Theme.muted
                : (root.variant === "seek"
                    ? Theme.accent
                    : (root.dragging ? root.accentHover : Theme.text))
            border.width: 2
            border.color: root.dimmed
                ? Theme.muted
                : (root.variant === "seek" ? root.accentHover : Theme.accent)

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
