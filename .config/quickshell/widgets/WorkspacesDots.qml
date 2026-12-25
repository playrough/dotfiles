import QtQuick
import qs.services
import qs.theme

Row {
    id: root

    property string screenName: ""

    spacing: 6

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

            width: glow.width
            height: 28

            Rectangle {
                id: glow

                anchors.centerIn: parent
                width: dot.active ? 34 : 16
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
                        duration: 200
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
                width: dot.active ? 26 : 8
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

                Behavior on width {
                    NumberAnimation {
                        duration: 200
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

            MouseArea {
                id: hoverArea
                anchors.fill: parent
                // grow the clickable area a bit so thin pills are easy to hit
                anchors.margins: -4
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Workspace.focusWorkspace(dot.workspaceId, root.screenName)
            }
        }
    }
}
