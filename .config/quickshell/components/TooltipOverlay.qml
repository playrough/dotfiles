import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.theme

PanelWindow {
    id: overlay

    property var barWindow: null
    property string activeScreenName: ""

    readonly property bool onScreen: activeScreenName !== "" && Tooltip.screenName === activeScreenName

    // The bar is top-anchored and horizontally centered by layer-shell.
    readonly property real barOffsetX: barWindow ? (overlay.width - barWindow.width) / 2 : 0
    readonly property real barOffsetY: barWindow ? barWindow.margins.top : 0

    color: "transparent"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "nshell-tooltip"
    mask: Region {}

    readonly property int gap: 6
    property real reveal: Tooltip.shown && onScreen ? 1 : 0

    Behavior on reveal {
        NumberAnimation {
            duration: Tooltip.shown && onScreen ? 160 : 120
            easing.type: Tooltip.shown && onScreen ? Easing.OutCubic : Easing.InCubic
        }
    }

    visible: reveal > 0.001

    Rectangle {
        anchors.fill: tip
        anchors.topMargin: 3
        z: -1
        radius: tip.radius
        color: "#000000"
        opacity: 0.3 * overlay.reveal
    }

    Rectangle {
        id: tip

        readonly property int padH: 10
        readonly property int padV: 4

        width: tipLabel.implicitWidth + padH * 2
        height: tipLabel.implicitHeight + padV * 2

        x: Math.max(4, Math.min(overlay.width - width - 4, overlay.barOffsetX + Tooltip.anchorX - width / 2))

        y: {
            var above = overlay.barOffsetY + Tooltip.anchorTopY - overlay.gap - height;
            var below = overlay.barOffsetY + Tooltip.anchorBottomY + overlay.gap;
            var maxY = overlay.height - height - 4;
            var candidate = below;

            if (candidate > maxY && above >= 4)
                candidate = above;

            return Math.max(4, Math.min(maxY, candidate));
        }

        radius: Theme.panelRadius
        color: Qt.alpha(Theme.bg, .5)
        border.width: 1
        border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)
        opacity: overlay.reveal

        Text {
            id: tipLabel
            anchors.centerIn: parent
            text: Tooltip.text
            color: Theme.text
            font.family: Theme.mono
            font.pixelSize: 12
            font.letterSpacing: 1
            renderType: Text.NativeRendering
        }
    }
}
