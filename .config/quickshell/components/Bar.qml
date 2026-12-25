import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.widgets
import qs.services
import qs.theme

PanelWindow {
    id: bar

    property var controller: null
    property var barScreen: null

    readonly property string screenName: barScreen ? barScreen.name : ""

    screen: bar.barScreen

    anchors {
        top: true
    }

    margins {
        top: 12
    }

    WlrLayershell.namespace: "nshell-bar"

    readonly property int horizontalPadding: 16

    implicitHeight: 36
    implicitWidth: Math.ceil(mainRow.implicitWidth) + 2 * horizontalPadding

    color: "transparent"

    Component.onCompleted: if (bar.controller)
        bar.controller.registerBar(bar)
    Component.onDestruction: if (bar.controller)
        bar.controller.unregisterBar(bar)

    onBarScreenChanged: {
        if (!bar.controller)
            return;
        bar.controller.unregisterBar(bar);
        if (bar.barScreen)
            bar.controller.registerBar(bar);
    }

    Behavior on implicitWidth {
        NumberAnimation {
            duration: 180
            easing.type: Easing.OutCubic
        }
    }

    QtObject {
        id: barHost

        readonly property string screenName: bar.screenName
        readonly property var barWindow: bar

        function closePanels(except) {
            if (bar.controller)
                bar.controller.closePanels(except);
        }

        function closePanel(name) {
            return bar.controller ? bar.controller.closePanel(name) : false;
        }

        function togglePanel(name, owner) {
            return bar.controller ? bar.controller.togglePanel(name, owner, bar) : false;
        }

        function openPanel(name, owner) {
            return bar.controller ? bar.controller.openPanel(name, owner, bar) : false;
        }

        function togglePanelCentered(name) {
            return bar.controller ? bar.controller.togglePanelCentered(name) : false;
        }

        function openPanelCentered(name) {
            return bar.controller ? bar.controller.openPanelCentered(name) : false;
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: height / 2.8
        color: Qt.alpha(Theme.bg, .5)

        border.width: 1
        border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.20)

        // ──────────────────────────────
        Row {
            id: mainRow
            anchors {
                horizontalCenter: parent.horizontalCenter
                verticalCenter: parent.verticalCenter
            }
            spacing: 10

            // ── LEFT ──────────────────────────────────────────────
            Row {
                id: leftRow
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10

                LauncherWidget {
                    bar: barHost
                }

                Item {
                    anchors.verticalCenter: parent.verticalCenter
                    implicitWidth: workspacesRow.implicitWidth + 16
                    implicitHeight: 28

                    WorkspacesDots {
                        id: workspacesRow
                        anchors.centerIn: parent
                        screenName: bar.screenName
                    }
                }

                Row {
                    spacing: 10

                    NotificationWidget {
                        bar: barHost
                    }

                    CpuWidget {
                        bar: barHost
                    }

                    VolumeWidget {
                        bar: barHost
                    }

                    MemoryWidget {
                        bar: barHost
                    }
                }
            }

            // ── CENTER ────────────────────────────────────────────
            Row {
                id: centerRow
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10

                ClockWidget {
                    bar: barHost
                }
            }

            // ── RIGHT ─────────────────────────────────────────────
            Row {
                id: rightRow
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10

                Item {
                    id: mediaGroup
                    anchors.verticalCenter: parent.verticalCenter
                    implicitWidth: mediaRow.implicitWidth
                    implicitHeight: 28

                    Rectangle {
                        anchors.fill: parent
                        anchors.topMargin: 1
                        anchors.bottomMargin: 1
                        radius: 7
                        color: mediaWidget.hovered || cavaWidget.hovered ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14) : "transparent"
                        border.width: 1
                        border.color: mediaWidget.hovered || cavaWidget.hovered ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35) : "transparent"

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
                        id: mediaRow
                        anchors.centerIn: parent
                        spacing: -8

                        MediaWidget {
                            id: mediaWidget
                            bar: barHost
                            highlight: false
                        }

                        CavaWidget {
                            id: cavaWidget
                            bar: barHost
                            active: Media.playing
                            highlight: false
                        }
                    }
                }

                NetworkWidget {
                    bar: barHost
                }

                BluetoothWidget {
                    bar: barHost
                }

                WallpaperWidget {
                    bar: barHost
                }

                PowerWidget {
                    bar: barHost
                }

                BrightnessWidget {
                    bar: barHost
                }

                BatteryWidget {
                    bar: barHost
                }

                LogoutWidget {
                    bar: barHost
                }
            }
        }
    }
}
