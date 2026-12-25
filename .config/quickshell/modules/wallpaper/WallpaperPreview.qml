import QtQuick
import qs.services
import qs.theme

// Two-layer preview that cross-fades whenever the selected wallpaper changes.
// The inactive layer loads asynchronously and only swaps in once the image is
// ready, so fast clicks never flash an empty frame.
Item {
    id: root

    property string path: ""
    property int fadeDuration: 260
    property string targetPath: ""
    property string sourceA: ""
    property string sourceB: ""
    property string pendingPath: ""
    property bool pendingOnB: false
    property bool showingA: true

    readonly property bool hasImage: root.showingA ? imgA.status === Image.Ready : imgB.status === Image.Ready

    function request(p) {
        if (!p)
            return;
        if (p === root.targetPath)
            return;

        root.targetPath = p;
        var url = Wallpaper.mediaUrl(p);

        if (root.sourceA === "" && root.sourceB === "") {
            root.sourceA = url;
            root.showingA = true;
            root.pendingPath = "";
            return;
        }

        if (root.showingA) {
            root.sourceB = url;
            root.pendingOnB = true;
        } else {
            root.sourceA = url;
            root.pendingOnB = false;
        }
        root.pendingPath = p;
        Qt.callLater(root.trySwap);
    }

    function trySwap() {
        if (root.pendingPath === "" || root.pendingPath !== root.path)
            return;
        var img = root.pendingOnB ? imgB : imgA;
        if (img.status === Image.Ready) {
            root.showingA = !root.pendingOnB;
            root.pendingPath = "";
        }
    }

    onPathChanged: root.request(path)
    Component.onCompleted: if (path.length > 0)
        root.request(path)

    Text {
        anchors.centerIn: parent
        visible: !root.hasImage
        text: "image"
        color: Qt.rgba(Theme.subtext.r, Theme.subtext.g, Theme.subtext.b, 0.35)
        font.family: Theme.material
        font.pixelSize: 34
        renderType: Text.QtRendering
        font.variableAxes: ({
                "FILL": 0
            })
    }

    Image {
        id: imgA
        anchors.fill: parent
        source: root.sourceA
        sourceSize.width: 640
        sourceSize.height: 360
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
        smooth: true
        opacity: root.showingA && status === Image.Ready ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: root.fadeDuration
                easing.type: Easing.OutCubic
            }
        }

        onStatusChanged: root.trySwap()
    }

    Image {
        id: imgB
        anchors.fill: parent
        source: root.sourceB
        sourceSize.width: 640
        sourceSize.height: 360
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
        smooth: true
        opacity: !root.showingA && status === Image.Ready ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: root.fadeDuration
                easing.type: Easing.OutCubic
            }
        }

        onStatusChanged: root.trySwap()
    }
}
