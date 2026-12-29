import QtQuick
import qs.services
import qs.theme

// Workspace dots are laid out by their visible pill widths with one constant
// gap. The total width only depends on the workspace count (one active dot),
// so switching active workspace never reflows the bar.
Item {
    id: root

    property string screenName: ""

    readonly property int activeDotWidth: 26
    readonly property int inactiveDotWidth: 8
    readonly property int activeGlowWidth: 34
    readonly property int inactiveGlowWidth: 16
    readonly property int dotGap: 11
    readonly property int workspaceCount: dotModel.count
    readonly property bool hasActive: {
        const list = Workspace.workspaces;
        for (let i = 0; i < list.length; i++) {
            if (list[i].output === root.screenName && list[i].active === true)
                return true;
        }
        return false;
    }
    readonly property real targetWidth: {
        if (workspaceCount <= 0)
            return 0;
        const activeExtra = hasActive ? activeDotWidth - inactiveDotWidth : 0;
        return workspaceCount * inactiveDotWidth + activeExtra + (workspaceCount - 1) * dotGap;
    }

    implicitWidth: targetWidth
    width: implicitWidth
    implicitHeight: 28
    height: 28

    Behavior on implicitWidth {
        NumberAnimation {
            duration: Theme.durReveal
            easing.type: Easing.OutCubic
        }
    }

    function syncDots() {
        const next = Workspace.dotsFor(root.screenName);

        for (let i = dotModel.count - 1; i >= 0; i--) {
            const id = dotModel.get(i).workspaceId;
            let found = false;
            for (let n = 0; n < next.length; n++) {
                if (next[n].id === id) {
                    found = true;
                    break;
                }
            }
            if (!found)
                dotModel.remove(i);
        }

        for (let j = 0; j < next.length; j++) {
            const d = next[j];
            let at = -1;
            for (let k = 0; k < dotModel.count; k++) {
                if (dotModel.get(k).workspaceId === d.id) {
                    at = k;
                    break;
                }
            }

            if (at < 0) {
                dotModel.insert(Math.min(j, dotModel.count), {
                    "workspaceId": d.id,
                    "workspaceName": d.name,
                    "occupiedState": d.occupied === true,
                    "urgentState": d.urgent === true
                });
            } else {
                if (at !== j)
                    dotModel.move(at, j, 1);
                dotModel.setProperty(j, "workspaceName", d.name);
                dotModel.setProperty(j, "occupiedState", d.occupied === true);
                dotModel.setProperty(j, "urgentState", d.urgent === true);
            }
        }
    }

    onScreenNameChanged: syncDots()
    Component.onCompleted: syncDots()

    Connections {
        target: Workspace
        function onWorkspacesChanged() {
            root.syncDots();
        }
    }

    ListModel {
        id: dotModel
        dynamicRoles: true
    }

    Row {
        id: dotsRow

        anchors {
            left: parent.left
            verticalCenter: parent.verticalCenter
        }
        spacing: root.dotGap

        Repeater {
            model: dotModel

            delegate: Item {
                id: dot
                required property int workspaceId
                required property string workspaceName
                required property bool occupiedState
                required property bool urgentState

                readonly property bool active: workspaceId === Workspace.activeIdFor(root.screenName)
                readonly property bool occupied: occupiedState
                readonly property bool urgent: urgentState === true && !dot.active

                width: dot.active ? root.activeDotWidth : root.inactiveDotWidth
                height: 28
                opacity: 0

                Component.onCompleted: opacity = 1

                Behavior on width {
                    NumberAnimation {
                        duration: Theme.durPill
                        easing.type: Easing.OutCubic
                    }
                }

                Behavior on opacity {
                    NumberAnimation {
                        duration: Theme.durReveal
                        easing.type: Theme.easeOut
                    }
                }

                Rectangle {
                    id: glow

                    anchors.centerIn: parent
                    width: dot.active ? root.activeGlowWidth : root.inactiveGlowWidth
                    height: 16
                    radius: 8

                    color: dot.urgent ? Theme.urgent : Theme.accent
                    opacity: dot.active ? 0.20 : dot.urgent ? 0.24 : dot.occupied ? 0.18 : 0.06

                    Behavior on color {
                        ColorAnimation {
                            duration: Theme.durHover
                        }
                    }

                    scale: hoverArea.containsMouse ? 1.15 : 1.0

                    Behavior on width {
                        NumberAnimation {
                            duration: Theme.durPill
                            easing.type: Easing.OutCubic
                        }
                    }

                    Behavior on opacity {
                        NumberAnimation {
                            duration: 200
                            easing.type: Easing.OutCubic
                        }
                    }

                    Behavior on scale {
                        NumberAnimation {
                            duration: 200
                            easing.type: Easing.OutCubic
                        }
                    }
                }

                Rectangle {
                    id: pill

                    anchors.centerIn: parent
                    width: parent.width
                    height: 8
                    radius: 4

                    color: dot.urgent ? Theme.urgent : Theme.accent
                    opacity: dot.active ? 1.0 : (dot.urgent || dot.occupied) ? 1.0 : 0.25

                    Behavior on color {
                        ColorAnimation {
                            duration: Theme.durHover
                        }
                    }

                    scale: hoverArea.containsMouse ? 1.15 : 1.0

                    Behavior on opacity {
                        NumberAnimation {
                            duration: 200
                            easing.type: Easing.OutCubic
                        }
                    }

                    Behavior on scale {
                        NumberAnimation {
                            duration: 200
                            easing.type: Easing.OutCubic
                        }
                    }
                }

                MouseArea {
                    id: hoverArea
                    anchors.fill: parent
                    anchors.leftMargin: -root.dotGap / 2
                    anchors.rightMargin: -root.dotGap / 2
                    anchors.topMargin: -4
                    anchors.bottomMargin: -4
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Workspace.focusWorkspace(dot.workspaceId, root.screenName)
                }
            }
        }
    }
}
