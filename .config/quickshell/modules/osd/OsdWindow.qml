import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.theme

PanelWindow {
    id: window

    property real reveal: Osd.shown ? 1 : 0

    visible: reveal > 0.001
    color: "transparent"
    anchors.bottom: true
    margins.bottom: 24
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "nshell-osd"
    mask: Region {}

    implicitWidth: box.width
    implicitHeight: box.height

    Behavior on reveal {
        NumberAnimation {
            duration: Osd.shown ? 150 : 140
            easing.type: Osd.shown ? Easing.OutCubic : Easing.InCubic
        }
    }

    Rectangle {
        id: box
        anchors.centerIn: parent
        width: osd.implicitWidth + 28
        height: osd.implicitHeight + 10

        Behavior on width {
            NumberAnimation {
                duration: Theme.anim
                easing.type: Theme.easeOut
            }
        }

        Behavior on height {
            NumberAnimation {
                duration: Theme.anim
                easing.type: Theme.easeOut
            }
        }

        radius: height / 2.4
        color: Qt.alpha(Theme.bg, .5)
        border.width: 1
        border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)
        opacity: window.reveal
        scale: 0.96 + 0.04 * window.reveal
        transformOrigin: Item.Center
        clip: true

        OsdContent {
            id: osd
            anchors.centerIn: parent
            kind: Osd.kind
            percent: Osd.percent
            muted: Osd.muted
            active: Osd.active
            title: Osd.title
            subtitle: Osd.subtitle
            iconName: Osd.iconName
        }
    }
}
