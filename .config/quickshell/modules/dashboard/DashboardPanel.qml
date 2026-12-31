import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components
import qs.theme

PanelWindow {
    id: win

    property var barWindow: null
    property bool open: false
    property bool centered: false
    property string activeTab: "performance"

    readonly property real barOffsetX: win.barWindow ? (win.width - win.barWindow.width) / 2 : 0
    readonly property real barOffsetY: win.barWindow ? win.barWindow.margins.top : 12
    readonly property real barBottom: win.barOffsetY + (win.barWindow ? win.barWindow.height : 36)
    readonly property int panelWidth: Math.min(760, Math.max(320, win.width - 24))

    readonly property var tabs: [
        {
            id: "performance",
            label: "PERFORMANCE",
            icon: "monitoring"
        },
        {
            id: "calendar",
            label: "CALENDAR",
            icon: "calendar_month"
        },
        {
            id: "media",
            label: "MEDIA",
            icon: "play_circle"
        }
    ]

    property real reveal: win.open ? 1 : 0

    property bool closeInstant: false

    function openTab(tab, owner) {
        var target = (tab && tab.length > 0) ? tab : "performance";

        if (win.open && win.activeTab === target) {
            win.close();
            return;
        }

        win.activeTab = target;
        win.open = true;
    }

    function toggle(owner) {
        win.openTab("performance", owner);
    }

    function close(instant) {
        if (!win.open)
            return;
        if (instant === true) {
            win.closeInstant = true;
            win.open = false;
            win.closeInstant = false;
        } else {
            win.open = false;
        }
    }

    function cycleTab(delta) {
        var cur = 0;
        for (var i = 0; i < win.tabs.length; i++) {
            if (win.tabs[i].id === win.activeTab) {
                cur = i;
                break;
            }
        }
        var next = (cur + delta + win.tabs.length) % win.tabs.length;
        win.activeTab = win.tabs[next].id;
    }

    function handleKey(event) {
        var key = event.key;
        var mods = event.modifiers;
        var shift = (mods & Qt.ShiftModifier) !== 0;

        if (key === Qt.Key_Escape) {
            win.close();
            return true;
        }

        if (key === Qt.Key_Tab || key === Qt.Key_Backtab) {
            win.cycleTab((key === Qt.Key_Backtab || shift) ? -1 : 1);
            return true;
        }

        if (win.activeTab === "media" && Media.active) {
            if (key === Qt.Key_Space) {
                Media.toggle();
                return true;
            }
            if (key === Qt.Key_H || key === Qt.Key_Left) {
                Media.previous();
                return true;
            }
            if (key === Qt.Key_L || key === Qt.Key_Right) {
                Media.next();
                return true;
            }
            if (key === Qt.Key_S) {
                Media.toggleShuffle();
                return true;
            }
            if (key === Qt.Key_O) {
                Media.cycleLoop();
                return true;
            }
        }
        return false;
    }

    visible: win.open || win.reveal > Theme.panelRevealCutoff
    color: "transparent"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: win.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "nshell-dashboard-panel"

    Behavior on reveal {
        enabled: !win.closeInstant

        NumberAnimation {
            duration: win.open ? Theme.durPanelOpen : Theme.durPanelClose
            easing.type: win.open ? Theme.easePanelOpen : Theme.easePanelClose
        }
    }

    onOpenChanged: {
        if (win.open)
            card.forceActiveFocus();
    }

    MouseArea {
        anchors.fill: parent
        onClicked: win.close()
    }

    Rectangle {
        id: card

        width: win.panelWidth
        height: win.centered ? Math.min(win.height - 48, col.implicitHeight + 28) : Math.min(win.height - win.barBottom - 24, col.implicitHeight + 28)
        radius: 10

        color: Theme.panelBg
        border.width: 1
        border.color: Qt.alpha(Theme.accent, 0.35)
        opacity: win.reveal
        scale: Theme.panelScaleFrom + (1 - Theme.panelScaleFrom) * win.reveal
        transformOrigin: Item.Center
        focus: win.open
        clip: true

        x: win.centered ? Math.round((win.width - width) / 2) : Math.round(Math.max(6, Math.min(win.width - width - 6, (win.width - width) / 2)))
        y: win.centered ? Math.round((win.height - height) / 2) + Theme.panelSlide * (1 - win.reveal) : Math.round(win.barBottom + 8 + Theme.panelSlide * (1 - win.reveal))

        Keys.onPressed: function (event) {
            if (win.handleKey(event))
                event.accepted = true;
        }

        MouseArea {
            anchors.fill: parent
            onClicked: {}
        }

        Column {
            id: col

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 14
            spacing: 10

            // ── header: title + tabs + close ────────────────────────────
            Item {
                width: parent.width
                height: 26

                Text {
                    id: title

                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "SYSTEM"
                    color: Theme.textSoft
                    font.family: Theme.mono
                    font.pixelSize: 14
                    font.letterSpacing: 2
                    font.weight: Font.Medium
                    renderType: Text.NativeRendering
                }

                Row {
                    anchors.left: title.right
                    anchors.leftMargin: 20
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Repeater {
                        model: win.tabs

                        delegate: Rectangle {
                            required property var modelData

                            readonly property bool active: win.activeTab === modelData.id

                            width: tabContent.implicitWidth + 20
                            height: 24
                            radius: 6
                            color: active ? Qt.alpha(Theme.accent, 0.16) : (tabMouse.containsMouse ? Theme.controlBgHover : Theme.controlBg)
                            border.width: 1
                            border.color: active ? Qt.alpha(Theme.accent, 0.5) : Qt.alpha(Theme.accent, 0.14)

                            Behavior on color {
                                ColorAnimation {
                                    duration: Theme.durHover
                                }
                            }

                            Row {
                                id: tabContent

                                anchors.centerIn: parent
                                spacing: 5

                                IconText {
                                    text: modelData.icon
                                    color: parent.parent.active ? Theme.accent : Theme.subtextSoft
                                    font.pixelSize: 14
                                    fill: 0
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.label
                                    color: parent.parent.active ? Theme.accent : Theme.subtextSoft
                                    font.family: Theme.mono
                                    font.pixelSize: 10
                                    font.letterSpacing: 1
                                    renderType: Text.NativeRendering
                                }
                            }

                            MouseArea {
                                id: tabMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.activeTab = modelData.id
                            }
                        }
                    }
                }

                Item {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 22
                    height: 22

                    IconText {
                        anchors.centerIn: parent
                        text: "close"
                        font.pixelSize: 14
                        color: closeArea.containsMouse ? Theme.urgent : Theme.subtextSoft

                        Behavior on color {
                            ColorAnimation {
                                duration: Theme.durHover
                            }
                        }
                    }

                    MouseArea {
                        id: closeArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.close()
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Qt.alpha(Theme.accent, 0.18)
            }

            // ── tab content ─────────────────────────────────────────────
            Item {
                id: content

                width: parent.width
                height: Math.max(performanceTab.implicitHeight, calendarTab.implicitHeight, mediaTab.implicitHeight, 300)

                PerformanceTab {
                    id: performanceTab
                    anchors.fill: parent
                    visible: win.open && win.activeTab === "performance"
                }

                CalendarTab {
                    id: calendarTab
                    anchors.fill: parent
                    visible: win.open && win.activeTab === "calendar"
                }

                MediaTab {
                    id: mediaTab
                    anchors.fill: parent
                    visible: win.open && win.activeTab === "media"
                }
            }
        }
    }
}
