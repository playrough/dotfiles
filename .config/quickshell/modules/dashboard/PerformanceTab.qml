import QtQuick
import qs.services
import qs.components
import qs.theme

Item {
    id: root

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    // Only sample GPU while this tab is actually visible.
    Binding {
        target: Perf
        property: "monitorGpu"
        value: root.visible
    }

    readonly property string cpuDetail: Perf.tempC > 0 ? Perf.tempC + "°C" : "N/A"

    readonly property string gpuDetail: {
        if (!Perf.gpuAvailable)
            return "N/A";
        if (Perf.gpuTempAvailable)
            return Perf.gpuTempC + "°C";
        if (Perf.gpuFreqMHz > 0)
            return (Perf.gpuFreqMHz / 1000).toFixed(1) + " GHz";
        return "";
    }

    readonly property string ramDetail: Perf.memTotalMiB > 0 ? Perf.memUsedGiB.toFixed(1) + " / " + Perf.memTotalGiB.toFixed(1) + " GiB" : ""

    // readonly property string storageDetail: {
    //     var device = Perf.diskDevice.length > 0 ? Perf.diskDevice : "root";
    //     if (Perf.diskTotalBytes <= 0)
    //         return device;
    //     var used = root.formatGib(Perf.diskUsedBytes);
    //     var total = root.formatGib(Perf.diskTotalBytes);
    //     return (Perf.diskDevice.length > 0 ? Perf.diskDevice + "\n" : "") + used + " / " + total + " GiB";
    // }

    readonly property string storageDetail: {
        if (Perf.diskTotalBytes <= 0)
            return "";
        var used = root.formatGib(Perf.diskUsedBytes);
        var total = root.formatGib(Perf.diskTotalBytes);
        return used + " / " + total + " GiB";
    }

    readonly property var netRows: [
        {
            label: "DOWNLOAD",
            value: root.formatRate(Perf.netDownBps),
            icon: "arrow_downward"
        },
        {
            label: "UPLOAD",
            value: root.formatRate(Perf.netUpBps),
            icon: "arrow_upward"
        },
        {
            label: "TOTAL",
            value: root.formatRate(Perf.netTotalBps),
            icon: "swap_vert"
        }
    ]

    readonly property var infoRows: [
        {
            label: "Host",
            value: Perf.hostName
        },
        {
            label: "OS",
            value: Perf.osName
        },
        {
            label: "Kernel",
            value: Perf.kernelVersion
        },
        {
            label: "CPU",
            value: Perf.cpuModel.length > 0 ? Perf.cpuModel + (Perf.cpuThreads > 0 ? " · " + Perf.cpuThreads + "T" : "") : ""
        },
        {
            label: "GPU",
            value: Perf.gpuName
        },
        {
            label: "Memory",
            value: Perf.memTotalGiB > 0 ? Perf.memTotalGiB.toFixed(1) + " GiB" : ""
        },
        {
            label: "Storage",
            value: Perf.diskDevice.length > 0 ? Perf.diskDevice + (Perf.diskModel.length > 0 ? " · " + Perf.diskModel : "") : ""
        },
        {
            label: "Uptime",
            value: root.formatUptime(Perf.uptimeSeconds)
        }
    ]

    function formatRate(bytesPerSec) {
        var v = Math.max(0, Number(bytesPerSec) || 0);
        if (v >= 1073741824)
            return (v / 1073741824).toFixed(1) + " GB/s";
        if (v >= 1048576)
            return (v / 1048576).toFixed(1) + " MB/s";
        if (v >= 1024)
            return (v / 1024).toFixed(1) + " KB/s";
        return Math.round(v) + " B/s";
    }

    function formatGib(bytes) {
        var v = Math.max(0, Number(bytes) || 0) / 1073741824;
        return v >= 100 ? String(Math.round(v)) : v.toFixed(1);
    }

    function formatUptime(seconds) {
        var s = Math.max(0, Math.floor(Number(seconds) || 0));
        var d = Math.floor(s / 86400);
        var h = Math.floor((s % 86400) / 3600);
        var m = Math.floor((s % 3600) / 60);

        if (d > 0)
            return d + "d " + String(h).padStart(2, "0") + "h " + String(m).padStart(2, "0") + "m";
        if (h > 0)
            return h + "h " + String(m).padStart(2, "0") + "m";
        return m + "m";
    }

    Row {
        id: row
        spacing: 22

        // ── resources: four rings ───────────────────────────────────────
        Column {
            width: 290
            spacing: 8

            Text {
                text: "RESOURCES"
                color: Theme.subtext
                font.family: Theme.mono
                font.pixelSize: 10
                font.letterSpacing: 1
                renderType: Text.NativeRendering
            }

            Grid {
                anchors.horizontalCenter: parent.horizontalCenter
                columns: 2
                columnSpacing: 16
                rowSpacing: 4

                RingGauge {
                    size: 108
                    value: Perf.cpuPercent
                    title: "CPU"
                    detail: root.cpuDetail
                }

                RingGauge {
                    size: 108
                    value: Perf.gpuPercent
                    title: "GPU"
                    detail: root.gpuDetail
                    available: Perf.gpuAvailable
                }

                RingGauge {
                    size: 108
                    value: Perf.memPercent
                    title: "RAM"
                    detail: root.ramDetail
                    available: Perf.memTotalMiB > 0
                }

                RingGauge {
                    size: 108
                    value: Perf.storagePercent
                    title: "DISK"
                    detail: root.storageDetail
                    available: Perf.diskTotalBytes > 0
                }
            }
        }

        // ── network + system info ───────────────────────────────────────
        Column {
            id: rightCol

            width: 420
            spacing: 8

            Item {
                width: parent.width
                height: 16

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "NETWORK"
                    color: Theme.subtext
                    font.family: Theme.mono
                    font.pixelSize: 10
                    font.letterSpacing: 1
                    renderType: Text.NativeRendering
                }

                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: Perf.netInterface.length > 0 ? Perf.netInterface : "no interface"
                    color: Theme.accent
                    font.family: Theme.mono
                    font.pixelSize: 10
                    renderType: Text.NativeRendering
                }
            }

            Row {
                width: parent.width
                spacing: 8

                Repeater {
                    model: root.netRows

                    delegate: Item {
                        required property var modelData

                        width: (rightCol.width - 16) / 3
                        height: 42

                        Row {
                            id: netLabelRow
                            anchors.left: parent.left
                            anchors.top: parent.top
                            spacing: 4

                            IconText {
                                text: modelData.icon
                                color: Theme.accent
                                font.pixelSize: 14
                                fill: 0
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.label
                                color: Theme.subtext
                                font.family: Theme.mono
                                font.pixelSize: 18
                                font.letterSpacing: 0.8
                                renderType: Text.NativeRendering
                            }
                        }

                        Text {
                            anchors.left: parent.left
                            anchors.bottom: parent.bottom
                            text: modelData.value
                            color: Theme.text
                            font.family: Theme.mono
                            font.pixelSize: 13
                            font.weight: Font.Medium
                            renderType: Text.NativeRendering
                        }
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
            }

            Text {
                text: "SYSTEM"
                color: Theme.subtext
                font.family: Theme.mono
                font.pixelSize: 10
                font.letterSpacing: 1
                renderType: Text.NativeRendering
            }

            Column {
                width: parent.width
                spacing: 2

                Repeater {
                    model: root.infoRows

                    delegate: Item {
                        required property var modelData

                        width: rightCol.width
                        height: visible ? 16 : 0
                        visible: modelData.value !== undefined && String(modelData.value).length > 0

                        Text {
                            id: infoLabel
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            width: 66
                            text: modelData.label
                            color: Theme.subtext
                            font.family: Theme.mono
                            font.pixelSize: 10
                            renderType: Text.NativeRendering
                        }

                        Text {
                            anchors.left: infoLabel.right
                            anchors.leftMargin: 8
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.value
                            color: Theme.text
                            font.family: Theme.mono
                            font.pixelSize: 10
                            elide: Text.ElideRight
                            renderType: Text.NativeRendering
                        }
                    }
                }
            }
        }
    }
}
