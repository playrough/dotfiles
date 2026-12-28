import QtQuick
import qs.services
import qs.components
import qs.theme

BarWidget {
    id: root

    readonly property string kind: Network.kind
    readonly property bool connected: Network.connected

    padding: 8
    contentSpacing: 6
    tip: Network.tooltipText

    onActivated: if (root.bar)
        root.bar.togglePanel("network", root)
    onSecondaryActivated: if (root.bar)
        root.bar.togglePanel("network", root)

    IconText {
        visible: root.kind === "ethernet"
        text: "lan"
        font.pixelSize: 18
        color: root.connected ? root.contentColor : Qt.alpha(root.contentColor, 0.55)

        Behavior on color {
            ColorAnimation {
                duration: Theme.durHover
            }
        }
    }

    WifiIcon {
        visible: root.kind !== "ethernet"
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -1.5
        size: 18
        signalStrength: Network.signal
        connected: Network.connected
        radioEnabled: Network.wifiEnabled && Network.wifiHardwareEnabled
        color: root.contentColor
    }

    TextMetrics {
        id: ssidMetrics
        font: ssidLabel.font
        text: ssidLabel.text
    }

    Item {
        id: ssidBox

        visible: root.kind === "wifi" && Network.ssid.length > 0
        width: visible ? Math.ceil(ssidLabel.implicitWidth) : 0
        implicitWidth: width
        implicitHeight: ssidLabel.implicitHeight
        anchors.verticalCenter: parent.verticalCenter

        UiText {
            id: ssidLabel
            width: parent.width
            text: Network.ssid
            color: root.contentColor
            font.pixelSize: 12
            font.letterSpacing: 0.5
        }
    }
}
