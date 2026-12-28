import QtQuick

// Crossfading lyric line with a soft rise/scale transition. Keeps the old and
// new lines in separate layers so the stage never dips to empty text.
Item {
    id: root

    property string text: ""
    property string snapKey: ""
    property color color: "#ffffff"
    property string fontFamily: ""
    property int pixelSize: 16
    property int fontWeight: Font.Normal
    property int horizontalAlignment: Text.AlignHCenter
    property int wrapMode: Text.WordWrap
    property int maximumLineCount: 4
    property int elide: Text.ElideRight
    property real lineHeight: 1.12

    property bool animateChanges: true
    property int durationOut: 180
    property int durationIn: 360
    property int heightDuration: 240
    property real shiftOut: 12
    property real shiftIn: 14
    property real scaleFrom: 0.94
    property real scaleToOut: 0.985

    property string frontText: ""
    property string backText: ""
    property bool ready: false
    property bool transitioning: false
    property bool snapPending: false
    property real boxHeight: 0

    implicitHeight: boxHeight

    Behavior on boxHeight {
        enabled: root.ready
        NumberAnimation {
            duration: root.heightDuration
            easing.type: Easing.OutCubic
        }
    }

    function snap() {
        changeAnim.stop();
        shrinkTimer.stop();
        finishTimer.stop();
        snapTimer.stop();
        root.transitioning = false;
        root.snapPending = false;
        root.backText = "";
        root.frontText = root.text;
        back.opacity = 0;
        back.y = 0;
        back.scale = 1;
        front.opacity = 1;
        front.y = 0;
        front.scale = 1;
        root.boxHeight = front.implicitHeight;
    }

    function syncHeight() {
        if (!root.transitioning)
            root.boxHeight = front.implicitHeight;
    }

    function handleTextChange() {
        if (!root.ready)
            return;
        if (root.snapPending) {
            root.snap();
            return;
        }
        if (root.text === root.frontText)
            return;
        if (!root.animateChanges || root.text.length === 0 || root.frontText.length === 0) {
            root.snap();
            return;
        }

        changeAnim.stop();
        shrinkTimer.stop();
        finishTimer.stop();

        root.backText = root.frontText;
        root.frontText = root.text;
        root.transitioning = true;

        front.opacity = 0;
        front.y = root.shiftIn;
        front.scale = root.scaleFrom;
        back.opacity = 1;
        back.y = 0;
        back.scale = 1;

        root.boxHeight = Math.max(front.implicitHeight, back.implicitHeight);
        changeAnim.restart();
        shrinkTimer.restart();
        finishTimer.restart();
    }

    Component.onCompleted: {
        root.frontText = root.text;
        root.boxHeight = front.implicitHeight;
        root.ready = true;
    }

    onTextChanged: {
        if (root.ready)
            root.handleTextChange();
    }

    onSnapKeyChanged: {
        if (!root.ready)
            return;
        if (root.text !== root.frontText) {
            root.snap();
        } else {
            root.snapPending = true;
            snapTimer.restart();
        }
    }

    onWidthChanged: {
        if (root.ready)
            Qt.callLater(root.syncHeight);
    }

    onPixelSizeChanged: {
        if (root.ready)
            Qt.callLater(root.syncHeight);
    }

    Timer {
        id: snapTimer
        interval: 0
        onTriggered: root.snapPending = false
    }

    Timer {
        id: shrinkTimer
        interval: root.durationOut + 10
        onTriggered: {
            if (root.transitioning)
                root.boxHeight = front.implicitHeight;
        }
    }

    Timer {
        id: finishTimer
        interval: root.durationIn
        onTriggered: {
            if (!root.transitioning)
                return;
            root.transitioning = false;
            root.backText = "";
            back.opacity = 0;
            back.y = 0;
            back.scale = 1;
            front.opacity = 1;
            front.y = 0;
            front.scale = 1;
            root.boxHeight = front.implicitHeight;
        }
    }

    ParallelAnimation {
        id: changeAnim

        NumberAnimation {
            target: front
            property: "opacity"
            from: 0
            to: 1
            duration: root.durationIn
            easing.type: Easing.OutCubic
        }

        NumberAnimation {
            target: front
            property: "y"
            from: root.shiftIn
            to: 0
            duration: root.durationIn
            easing.type: Easing.OutCubic
        }

        NumberAnimation {
            target: front
            property: "scale"
            from: root.scaleFrom
            to: 1
            duration: root.durationIn
            easing.type: Easing.OutCubic
        }

        NumberAnimation {
            target: back
            property: "opacity"
            from: 1
            to: 0
            duration: root.durationOut
            easing.type: Easing.InQuad
        }

        NumberAnimation {
            target: back
            property: "y"
            from: 0
            to: -root.shiftOut
            duration: root.durationOut
            easing.type: Easing.InQuad
        }

        NumberAnimation {
            target: back
            property: "scale"
            from: 1
            to: root.scaleToOut
            duration: root.durationOut
            easing.type: Easing.InQuad
        }
    }

    Text {
        id: back
        width: root.width
        text: root.backText
        visible: opacity > 0
        color: root.color
        font.family: root.fontFamily
        font.pixelSize: root.pixelSize
        font.weight: root.fontWeight
        horizontalAlignment: root.horizontalAlignment
        wrapMode: root.wrapMode
        maximumLineCount: root.maximumLineCount
        elide: root.elide
        lineHeight: root.lineHeight
        renderType: Text.NativeRendering
        textFormat: Text.PlainText
        opacity: 0
        transformOrigin: Item.Center
    }

    Text {
        id: front
        width: root.width
        text: root.frontText
        color: root.color
        font.family: root.fontFamily
        font.pixelSize: root.pixelSize
        font.weight: root.fontWeight
        horizontalAlignment: root.horizontalAlignment
        wrapMode: root.wrapMode
        maximumLineCount: root.maximumLineCount
        elide: root.elide
        lineHeight: root.lineHeight
        renderType: Text.NativeRendering
        textFormat: Text.PlainText
        transformOrigin: Item.Center
    }
}
