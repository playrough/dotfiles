import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.theme

WlSessionLockSurface {
    id: surface

    color: Theme.bg

    LockContent {
        anchors.fill: parent
    }
}
