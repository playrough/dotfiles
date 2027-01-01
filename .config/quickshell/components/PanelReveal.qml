import QtQuick
import qs.theme

// Drives a panel's reveal property with the duration and easing for the
// transition that is actually starting. Keeping this out of a Behavior avoids
// binding the animation parameters to the same open state that triggers it.
NumberAnimation {
    id: root

    property var panel: null

    target: panel
    property: "reveal"

    function run(isOpen, instant) {
        root.stop();
        if (!root.panel)
            return;
        if (instant === true) {
            root.panel.reveal = isOpen ? 1 : 0;
            return;
        }
        root.duration = isOpen ? Theme.durPanelOpen : Theme.durPanelClose;
        root.easing.type = isOpen ? Theme.easePanelOpen : Theme.easePanelClose;
        root.from = root.panel.reveal;
        root.to = isOpen ? 1 : 0;
        root.start();
    }
}
