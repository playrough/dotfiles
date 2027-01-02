import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.services
import qs.components
import qs.theme

// Centered clipboard history + emoji picker panel.
PanelWindow {
    id: win

    property var barWindow: null
    property bool open: false
    property bool centered: false
    property string activeTab: "clipboard"

    property string query: ""
    property string clipboardFilter: "all"
    property string emojiCategory: "all"
    property int selectedClip: -1
    property int selectedEmoji: -1

    property real reveal: 0
    property bool closeInstant: false
    property var imageRatios: ({})

    readonly property var tabs: [
        {
            id: "clipboard",
            label: "HISTORY",
            icon: "content_paste"
        },
        {
            id: "emoji",
            label: "EMOJI",
            icon: "emoji_emotions"
        }
    ]

    readonly property var clipItems: {
        var rev = Clipboard.rev;
        return Clipboard.filteredItems(win.query, win.clipboardFilter);
    }

    readonly property var emojiItems: {
        var rev = Clipboard.emojiRev;
        return Clipboard.filteredEmojis(win.query, win.emojiCategory);
    }

    readonly property var selectedClipItem: {
        var rev = Clipboard.rev;
        if (win.selectedClip < 0 || win.selectedClip >= win.clipItems.length)
            return null;
        return win.clipItems[win.selectedClip];
    }

    readonly property var selectedEmojiItem: {
        var rev = Clipboard.emojiRev;
        if (win.selectedEmoji < 0 || win.selectedEmoji >= win.emojiItems.length)
            return null;
        return win.emojiItems[win.selectedEmoji];
    }

    readonly property var clipboardChips: {
        var rev = Clipboard.rev;
        var textCount = 0;
        var imageCount = 0;
        for (var i = 0; i < Clipboard.history.length; ++i) {
            var item = Clipboard.history[i];
            if (!item)
                continue;
            if (item.kind === "text")
                textCount++;
            else if (item.kind === "image")
                imageCount++;
        }
        return [
            {
                id: "all",
                label: "ALL",
                count: Clipboard.history.length
            },
            {
                id: "text",
                label: "TEXT",
                count: textCount
            },
            {
                id: "image",
                label: "IMAGES",
                count: imageCount
            }
        ];
    }

    readonly property var emojiChips: {
        var rev = Clipboard.emojiRev;
        var out = [];
        for (var i = 0; i < Clipboard.emojiCategories.length; ++i) {
            var cat = Clipboard.emojiCategories[i];
            out.push({
                id: cat.id,
                label: cat.label
            });
        }
        return out;
    }

    readonly property var activeChips: win.activeTab === "clipboard" ? win.clipboardChips : win.emojiChips
    readonly property string activeFilter: win.activeTab === "clipboard" ? win.clipboardFilter : win.emojiCategory

    readonly property string panelTitle: "CLIPBOARD"
    readonly property string headerIcon: win.activeTab === "clipboard" ? "content_paste" : "emoji_emotions"
    readonly property string searchPlaceholder: win.activeTab === "clipboard" ? "Search clipboard history…" : "Search emoji by name or keyword…"
    readonly property string footerHint: win.activeTab === "clipboard" ? "ESC close · TAB emoji · ↑↓ / ^J^K move · ENTER copy · ^D delete · ^C clear all" : "ESC close · TAB history · ↑↓ / ^J^K move · ^H^L row · ENTER copy"

    readonly property real cardWidth: Math.min(780, Math.max(280, win.width - 64))
    readonly property real chromeHeight: 194
    readonly property real maxCardHeight: Math.min(620, Math.max(300, win.height - 120))
    readonly property real maxContentHeight: Math.max(120, win.maxCardHeight - win.chromeHeight)
    readonly property real minContentHeight: Math.min(160, win.maxContentHeight)
    readonly property int emojiColumns: Math.max(8, Math.floor((win.cardWidth - 28 - 7) / 54))
    readonly property bool showClipPreview: win.activeTab === "clipboard" && win.cardWidth >= 640 && win.clipItems.length > 0
    readonly property real previewWidth: Math.min(320, Math.max(248, Math.round(win.cardWidth * 0.4)))
    readonly property real previewChromeHeight: 70
    readonly property real previewStagePad: 16
    readonly property real previewTextPad: 22
    readonly property real previewIdealWidth: Math.max(1, win.previewWidth - 40)
    readonly property real previewTextWidth: Math.max(60, win.previewWidth - 52)
    readonly property real previewImageMaxHeight: Math.max(120, Math.min(360, win.maxContentHeight - win.previewChromeHeight - win.previewStagePad))
    readonly property real previewTextMaxHeight: Math.max(80, Math.min(320, win.maxContentHeight - win.previewChromeHeight - win.previewTextPad))

    readonly property real selectedImageAspect: {
        var item = win.selectedClipItem;
        var ratio = item && item.kind === "image" ? Number(win.imageRatios[item.key]) : 0;
        return ratio > 0 ? ratio : 1.6;
    }
    readonly property real previewImageHeight: Math.min(win.previewImageMaxHeight, win.previewIdealWidth / Math.max(0.1, win.selectedImageAspect))
    readonly property bool previewingImage: win.showClipPreview && win.selectedClipItem !== null && win.selectedClipItem.kind === "image"
    readonly property real previewTextHeight: Math.max(80, Math.min(win.previewTextMaxHeight, previewTextMeasure.implicitHeight + 4))
    readonly property real previewStageHeight: {
        var item = win.selectedClipItem;
        if (item && item.kind === "image")
            return win.previewImageHeight + win.previewStagePad;
        if (item && item.kind === "text")
            return win.previewTextHeight + win.previewTextPad;
        return 180;
    }
    readonly property real previewContentHeight: win.previewChromeHeight + win.previewStageHeight
    readonly property real clipboardContentHeight: {
        if (win.clipItems.length === 0)
            return 160;
        if (win.showClipPreview)
            return win.previewContentHeight;
        return win.clipItems.length * 64;
    }
    readonly property real emojiContentHeight: {
        if (win.emojiItems.length === 0)
            return 160;
        return Math.ceil(win.emojiItems.length / win.emojiColumns) * 50;
    }
    readonly property real panelContentHeight: {
        var height = win.activeTab === "clipboard" ? win.clipboardContentHeight : win.emojiContentHeight;
        var minHeight = win.previewingImage ? 0 : win.minContentHeight;
        height = Math.max(minHeight, Math.min(win.maxContentHeight, height));
        return Math.round(height);
    }
    readonly property real cardHeight: win.chromeHeight + win.panelContentHeight

    function syncPreviewImageRatio() {
        if (!clipPreview || !clipPreview.isImage || !clipPreview.previewItem || !previewImage)
            return;
        if (previewImage.status !== Image.Ready)
            return;
        if (String(previewImage.source) !== clipPreview.imageSource)
            return;
        if (previewImage.implicitWidth <= 0 || previewImage.implicitHeight <= 0)
            return;
        var key = clipPreview.previewItem.key;
        var ratio = previewImage.implicitWidth / previewImage.implicitHeight;
        if (!isFinite(ratio) || ratio <= 0)
            return;
        if (Math.abs(Number(win.imageRatios[key]) - ratio) < 0.0001)
            return;
        var next = Object.assign({}, win.imageRatios);
        next[key] = ratio;
        win.imageRatios = next;
    }

    function switchTab(id) {
        if (win.activeTab !== id)
            win.activeTab = id;
        if (searchField)
            searchField.forceActiveFocus();
    }

    function cycleTab(delta) {
        var n = win.tabs.length;
        if (n === 0)
            return;
        var cur = 0;
        for (var i = 0; i < n; ++i) {
            if (win.tabs[i].id === win.activeTab) {
                cur = i;
                break;
            }
        }
        win.switchTab(win.tabs[(cur + delta + n) % n].id);
    }

    function resetForTab() {
        win.query = "";
        if (searchField && searchField.text.length > 0)
            searchField.text = "";
        if (win.activeTab === "clipboard") {
            win.clipboardFilter = "all";
            win.selectedClip = win.clipItems.length > 0 ? 0 : -1;
            Qt.callLater(win.positionClip);
        } else {
            win.emojiCategory = "all";
            win.selectedEmoji = win.emojiItems.length > 0 ? 0 : -1;
            Qt.callLater(win.positionEmoji);
        }
    }

    function selectChip(id) {
        if (win.activeTab === "clipboard") {
            if (win.clipboardFilter !== id) {
                win.clipboardFilter = id;
                win.selectedClip = win.clipItems.length > 0 ? 0 : -1;
                Qt.callLater(win.positionClip);
            }
        } else {
            if (win.query.length > 0) {
                win.query = "";
                if (searchField && searchField.text.length > 0)
                    searchField.text = "";
            }
            if (win.emojiCategory !== id) {
                win.emojiCategory = id;
                win.selectedEmoji = win.emojiItems.length > 0 ? 0 : -1;
                Qt.callLater(win.positionEmoji);
            }
        }
        if (searchField)
            searchField.forceActiveFocus();
    }

    function positionClip() {
        if (!clipList || win.selectedClip < 0)
            return;
        clipList.positionViewAtIndex(win.selectedClip, ListView.Contain);
    }

    function positionEmoji() {
        if (!emojiGrid || win.selectedEmoji < 0)
            return;
        emojiGrid.positionViewAtIndex(win.selectedEmoji, GridView.Contain);
    }

    function moveClip(delta) {
        var n = win.clipItems.length;
        if (n === 0) {
            win.selectedClip = -1;
            return;
        }
        var cur = win.selectedClip;
        if (cur < 0 || cur >= n)
            cur = delta > 0 ? -1 : n;
        var next = Math.max(0, Math.min(n - 1, cur + delta));
        if (next !== win.selectedClip) {
            win.selectedClip = next;
            win.positionClip();
        }
    }

    function moveEmoji(dx, dy) {
        var n = win.emojiItems.length;
        if (n === 0) {
            win.selectedEmoji = -1;
            return;
        }
        var cur = win.selectedEmoji;
        if (cur < 0 || cur >= n) {
            win.selectedEmoji = 0;
            win.positionEmoji();
            return;
        }
        var cols = win.emojiColumns;
        var next = cur + dy * cols + dx;
        if (next < 0)
            next = 0;
        if (next >= n)
            next = n - 1;
        if (next !== win.selectedEmoji) {
            win.selectedEmoji = next;
            win.positionEmoji();
        }
    }

    function moveSelection(delta) {
        if (win.activeTab === "clipboard")
            win.moveClip(delta);
        else
            win.moveEmoji(0, delta);
    }

    function movePage(delta) {
        if (win.activeTab === "clipboard") {
            win.moveClip(delta * 8);
            return;
        }
        var dir = delta > 0 ? 1 : -1;
        win.moveEmoji(0, dir * 4);
    }

    function selectEdge(last) {
        if (win.activeTab === "clipboard") {
            if (win.clipItems.length === 0)
                return;
            win.selectedClip = last ? win.clipItems.length - 1 : 0;
            win.positionClip();
        } else {
            if (win.emojiItems.length === 0)
                return;
            win.selectedEmoji = last ? win.emojiItems.length - 1 : 0;
            win.positionEmoji();
        }
    }

    function copyClipboardIndex(index) {
        if (index < 0 || index >= win.clipItems.length)
            return;
        var item = win.clipItems[index];
        win.selectedClip = index;
        Clipboard.copyItem(item);
        win.close();
    }

    function copyEmojiIndex(index) {
        if (index < 0 || index >= win.emojiItems.length)
            return;
        var item = win.emojiItems[index];
        win.selectedEmoji = index;
        Clipboard.copyEmoji(item.emoji);
        win.close();
    }

    function activateSelected() {
        if (win.activeTab === "clipboard") {
            var idx = win.selectedClip;
            if (idx < 0 || idx >= win.clipItems.length)
                idx = win.clipItems.length > 0 ? 0 : -1;
            win.copyClipboardIndex(idx);
            return;
        }
        var eidx = win.selectedEmoji;
        if (eidx < 0 || eidx >= win.emojiItems.length)
            eidx = win.emojiItems.length > 0 ? 0 : -1;
        win.copyEmojiIndex(eidx);
    }

    function deleteSelectedClip() {
        if (win.activeTab !== "clipboard")
            return;
        var idx = win.selectedClip;
        if (idx < 0 || idx >= win.clipItems.length)
            return;
        Clipboard.deleteItem(win.clipItems[idx].key);
        if (searchField)
            searchField.forceActiveFocus();
    }

    function deleteClipboardIndex(index) {
        if (index < 0 || index >= win.clipItems.length)
            return;
        Clipboard.deleteItem(win.clipItems[index].key);
    }

    function clearClipboardHistory() {
        Clipboard.clearHistory();
        win.selectedClip = -1;
        Qt.callLater(function () {
            if (clipList)
                clipList.positionViewAtBeginning();
        });
        if (searchField)
            searchField.forceActiveFocus();
    }

    function handleKey(event) {
        var key = event.key;
        var mods = event.modifiers || 0;
        var ctrl = (mods & Qt.ControlModifier) !== 0;

        if (ctrl && key === Qt.Key_C) {
            if (win.activeTab === "clipboard") {
                if (Clipboard.history.length > 0)
                    win.clearClipboardHistory();
                return true;
            }
            return false;
        }

        if (key === Qt.Key_Escape) {
            win.close();
            return true;
        }

        if (key === Qt.Key_Tab || key === Qt.Key_Backtab) {
            var backward = key === Qt.Key_Backtab || (mods & Qt.ShiftModifier) !== 0;
            win.cycleTab(backward ? -1 : 1);
            return true;
        }

        if (key === Qt.Key_Return || key === Qt.Key_Enter) {
            win.activateSelected();
            return true;
        }

        if (key === Qt.Key_Down || (ctrl && key === Qt.Key_J)) {
            win.moveSelection(1);
            return true;
        }
        if (key === Qt.Key_Up || (ctrl && key === Qt.Key_K)) {
            win.moveSelection(-1);
            return true;
        }
        if (win.activeTab === "emoji") {
            if (ctrl && key === Qt.Key_L) {
                win.moveEmoji(1, 0);
                return true;
            }
            if (ctrl && key === Qt.Key_H) {
                win.moveEmoji(-1, 0);
                return true;
            }
        }
        if (key === Qt.Key_PageDown) {
            win.movePage(1);
            return true;
        }
        if (key === Qt.Key_PageUp) {
            win.movePage(-1);
            return true;
        }
        if (key === Qt.Key_Home) {
            win.selectEdge(false);
            return true;
        }
        if (key === Qt.Key_End) {
            win.selectEdge(true);
            return true;
        }
        if (ctrl && key === Qt.Key_D) {
            win.deleteSelectedClip();
            return true;
        }
        return false;
    }

    function toggle(tab) {
        var target = (tab === "emoji" || tab === "clipboard") ? tab : "";
        if (win.open) {
            if (target.length > 0 && win.activeTab !== target) {
                win.activeTab = target;
                if (searchField)
                    searchField.forceActiveFocus();
                return;
            }
            win.close();
            return;
        }
        if (target.length > 0)
            win.activeTab = target;
        win.open = true;
    }

    function openPanel(tab) {
        if (tab === "emoji" || tab === "clipboard")
            win.activeTab = tab;
        win.open = true;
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

    onOpenChanged: {
        revealAnim.run(win.open, win.closeInstant);
        if (win.open) {
            win.resetForTab();
            focusTimer.restart();
        } else {
            focusTimer.stop();
            win.query = "";
            if (searchField && searchField.text.length > 0)
                searchField.text = "";
        }
    }

    onActiveTabChanged: {
        if (!win.open)
            return;
        win.resetForTab();
        if (searchField)
            searchField.forceActiveFocus();
    }

    onClipItemsChanged: {
        if (!win.open || win.activeTab !== "clipboard")
            return;
        if (win.clipItems.length === 0) {
            win.selectedClip = -1;
            return;
        }
        if (win.selectedClip < 0 || win.selectedClip >= win.clipItems.length)
            win.selectedClip = Math.min(win.selectedClip < 0 ? 0 : win.selectedClip, win.clipItems.length - 1);
        Qt.callLater(win.positionClip);
    }

    onEmojiItemsChanged: {
        if (!win.open || win.activeTab !== "emoji")
            return;
        if (win.emojiItems.length === 0) {
            win.selectedEmoji = -1;
            return;
        }
        if (win.selectedEmoji < 0 || win.selectedEmoji >= win.emojiItems.length)
            win.selectedEmoji = 0;
        Qt.callLater(win.positionEmoji);
    }

    Timer {
        id: focusTimer
        interval: 50
        repeat: false
        onTriggered: if (win.open && searchField) {
            searchField.forceActiveFocus();
            searchField.cursorPosition = searchField.text.length;
        }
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
    WlrLayershell.namespace: "nshell-clipboard-panel"

    PanelReveal {
        id: revealAnim
        panel: win
    }

    MouseArea {
        anchors.fill: parent
        onClicked: if (win.open)
            win.close()
    }

    Text {
        id: previewTextMeasure
        visible: false
        width: win.previewTextWidth
        text: {
            var item = win.selectedClipItem;
            return item && item.kind === "text" ? item.text : "";
        }
        font.family: Theme.mono
        font.pixelSize: 12
        lineHeight: 1.35
        wrapMode: Text.WrapAtWordBoundaryOrAnywhere
        textFormat: Text.PlainText
        renderType: Text.NativeRendering
    }

    Rectangle {
        id: card
        width: win.cardWidth
        height: win.cardHeight
        anchors.centerIn: parent
        radius: Theme.radius
        color: Theme.panelBg
        border.width: 1
        border.color: Qt.alpha(Theme.accent, 0.3)
        clip: true
        focus: win.open

        Behavior on height {
            NumberAnimation {
                duration: 220
                easing.type: Theme.easeOut
            }
        }

        opacity: win.reveal
        scale: Theme.panelScaleFrom + (1 - Theme.panelScaleFrom) * win.reveal
        transformOrigin: Item.Center
        transform: Translate {
            y: Theme.panelSlide * (1 - win.reveal)
        }

        Keys.onPressed: function (event) {
            if (win.handleKey(event))
                event.accepted = true;
        }

        MouseArea {
            anchors.fill: parent
            onClicked: if (win.open && searchField)
                searchField.forceActiveFocus()
        }

        // Subtle accent edge along the top of the card.
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 18
            anchors.rightMargin: 18
            height: 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop {
                    position: 0.0
                    color: "transparent"
                }
                GradientStop {
                    position: 0.5
                    color: Qt.alpha(Theme.accent, 0.45)
                }
                GradientStop {
                    position: 1.0
                    color: "transparent"
                }
            }
        }

        ColumnLayout {
            id: content
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10

            // ── Header ─────────────────────────────────────────────
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 34

                Rectangle {
                    id: headerIconTile
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: 32
                    height: 32
                    radius: 10
                    color: Qt.alpha(Theme.accent, 0.14)
                    border.width: 1
                    border.color: Qt.alpha(Theme.accent, 0.32)

                    IconText {
                        anchors.centerIn: parent
                        text: win.headerIcon
                        font.pixelSize: 17
                        fill: 0
                        color: Theme.accent
                    }
                }

                Text {
                    id: headerTitle
                    anchors.left: headerIconTile.right
                    anchors.leftMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: win.panelTitle
                    color: Theme.textSoft
                    font.family: Theme.mono
                    font.pixelSize: 13
                    font.letterSpacing: 1.8
                    font.weight: Font.Medium
                    renderType: Text.NativeRendering
                }

                Row {
                    anchors.left: headerTitle.right
                    anchors.leftMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Repeater {
                        model: win.tabs

                        Rectangle {
                            id: tabPill
                            required property var modelData
                            readonly property bool active: win.activeTab === tabPill.modelData.id

                            width: tabRow.implicitWidth + 20
                            height: 27
                            radius: 9
                            color: tabPill.active ? Qt.alpha(Theme.accent, 0.16) : (tabMouse.containsMouse ? Theme.controlBgHover : Theme.controlBg)
                            border.width: 1
                            border.color: tabPill.active ? Qt.alpha(Theme.accent, 0.5) : Qt.alpha(Theme.accent, 0.14)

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

                            Row {
                                id: tabRow
                                anchors.centerIn: parent
                                spacing: 5

                                IconText {
                                    text: tabPill.modelData.icon
                                    font.pixelSize: 13
                                    fill: 0
                                    color: tabPill.active ? Theme.accent : Theme.subtextSoft
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: tabPill.modelData.label
                                    color: tabPill.active ? Theme.accent : Theme.subtextSoft
                                    font.family: Theme.mono
                                    font.pixelSize: 10
                                    font.bold: tabPill.active
                                    font.letterSpacing: 0.8
                                    renderType: Text.NativeRendering
                                }
                            }

                            MouseArea {
                                id: tabMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.switchTab(tabPill.modelData.id)
                            }
                        }
                    }
                }

                Item {
                    id: clearAllButton
                    anchors.right: closeButton.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    visible: win.activeTab === "clipboard" && Clipboard.history.length > 0
                    width: visible ? clearAllRow.implicitWidth + 18 : 0
                    height: 26

                    Rectangle {
                        anchors.fill: parent
                        radius: 8
                        color: clearAllMouse.containsMouse ? Qt.alpha(Theme.urgent, 0.14) : Theme.controlBg
                        border.width: 1
                        border.color: clearAllMouse.containsMouse ? Qt.alpha(Theme.urgent, 0.4) : Qt.alpha(Theme.accent, 0.14)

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
                        id: clearAllRow
                        anchors.centerIn: parent
                        spacing: 4

                        IconText {
                            text: "delete_sweep"
                            font.pixelSize: 13
                            fill: 0
                            color: clearAllMouse.containsMouse ? Theme.urgent : Theme.subtextSoft
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "CLEAR"
                            color: clearAllMouse.containsMouse ? Theme.urgent : Theme.subtextSoft
                            font.family: Theme.mono
                            font.pixelSize: 9
                            font.bold: true
                            font.letterSpacing: 0.6
                            renderType: Text.NativeRendering
                        }
                    }

                    MouseArea {
                        id: clearAllMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.clearClipboardHistory()
                    }
                }

                Item {
                    id: closeButton
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 24
                    height: 24

                    IconText {
                        anchors.centerIn: parent
                        text: "close"
                        font.pixelSize: 15
                        fill: 0
                        color: closeMouse.containsMouse ? Theme.urgent : Theme.subtextSoft

                        Behavior on color {
                            ColorAnimation {
                                duration: Theme.durHover
                            }
                        }
                    }

                    MouseArea {
                        id: closeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.close()
                    }
                }
            }

            // ── Search ─────────────────────────────────────────────
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 44
                radius: 11
                color: Theme.fieldBg
                border.width: 1
                border.color: (searchField.activeFocus || win.query.length > 0) ? Qt.alpha(Theme.accent, 0.55) : Qt.alpha(Theme.accent, 0.18)

                Behavior on border.color {
                    ColorAnimation {
                        duration: Theme.durHover
                    }
                }

                IconText {
                    id: searchIcon
                    anchors.left: parent.left
                    anchors.leftMargin: 13
                    text: "search"
                    font.pixelSize: 18
                    fill: 0
                    color: searchField.activeFocus ? Theme.accent : Theme.subtextSoft

                    Behavior on color {
                        ColorAnimation {
                            duration: Theme.durHover
                        }
                    }
                }

                Text {
                    anchors.left: searchField.left
                    anchors.right: searchField.right
                    anchors.verticalCenter: searchField.verticalCenter
                    visible: searchField.text.length === 0
                    text: win.searchPlaceholder
                    color: Qt.alpha(Theme.subtext, 0.65)
                    font.family: Theme.mono
                    font.pixelSize: 14
                    elide: Text.ElideRight
                    renderType: Text.NativeRendering
                }

                TextInput {
                    id: searchField
                    anchors.left: searchIcon.right
                    anchors.leftMargin: 10
                    anchors.right: clearSearchButton.left
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    height: parent.height
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.textSoft
                    selectionColor: Theme.accent
                    selectedTextColor: Theme.bg
                    font.family: Theme.mono
                    font.pixelSize: 14
                    clip: true
                    selectByMouse: true
                    activeFocusOnTab: false

                    onTextChanged: {
                        if (win.query !== searchField.text) {
                            win.query = searchField.text;
                            if (win.activeTab === "clipboard") {
                                win.selectedClip = win.clipItems.length > 0 ? 0 : -1;
                                Qt.callLater(win.positionClip);
                            } else {
                                if (searchField.text.length > 0 && win.emojiCategory !== "all")
                                    win.emojiCategory = "all";
                                win.selectedEmoji = win.emojiItems.length > 0 ? 0 : -1;
                                Qt.callLater(win.positionEmoji);
                            }
                        }
                    }

                    Keys.onPressed: function (event) {
                        if (win.handleKey(event))
                            event.accepted = true;
                    }
                }

                Item {
                    id: clearSearchButton
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    width: 26
                    height: 26
                    visible: searchField.text.length > 0

                    IconText {
                        anchors.centerIn: parent
                        text: "close"
                        font.pixelSize: 14
                        fill: 0
                        color: clearSearchMouse.containsMouse ? Theme.urgent : Theme.subtextSoft
                    }

                    MouseArea {
                        id: clearSearchMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            searchField.text = "";
                            win.query = "";
                            if (win.activeTab === "clipboard")
                                win.selectedClip = win.clipItems.length > 0 ? 0 : -1;
                            else
                                win.selectedEmoji = win.emojiItems.length > 0 ? 0 : -1;
                            searchField.forceActiveFocus();
                        }
                    }
                }
            }

            // ── Chips ──────────────────────────────────────────────
            Flickable {
                id: chipFlick
                Layout.fillWidth: true
                Layout.preferredHeight: 28
                contentWidth: chipRow.implicitWidth
                contentHeight: height
                interactive: contentWidth > width
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.HorizontalFlick
                clip: true

                Row {
                    id: chipRow
                    height: parent.height
                    spacing: 4

                    Repeater {
                        model: win.activeChips

                        Rectangle {
                            id: chip
                            required property var modelData
                            readonly property bool active: win.activeFilter === chip.modelData.id

                            width: chipContent.implicitWidth + 20
                            height: chipRow.height
                            radius: height / 2
                            color: chip.active ? Qt.alpha(Theme.accent, 0.16) : (chipMouse.containsMouse ? Theme.controlBgHover : Theme.controlBg)
                            border.width: 1
                            border.color: chip.active ? Qt.alpha(Theme.accent, 0.5) : Qt.alpha(Theme.accent, 0.14)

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

                            Row {
                                id: chipContent
                                anchors.centerIn: parent
                                spacing: 4

                                IconText {
                                    visible: !!chip.modelData.icon && String(chip.modelData.icon).length > 0
                                    text: chip.modelData.icon || ""
                                    font.pixelSize: 12
                                    fill: 0
                                    color: chip.active ? Theme.accent : Theme.subtextSoft
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: chip.modelData.label
                                    color: chip.active ? Theme.accent : Theme.subtextSoft
                                    font.family: Theme.mono
                                    font.pixelSize: 10
                                    font.bold: chip.active
                                    font.letterSpacing: 0.5
                                    renderType: Text.NativeRendering
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: chip.modelData.count !== undefined
                                    text: chip.modelData.count !== undefined ? String(chip.modelData.count) : ""
                                    color: Qt.alpha(Theme.subtext, 0.6)
                                    font.family: Theme.mono
                                    font.pixelSize: 9
                                    renderType: Text.NativeRendering
                                }
                            }

                            MouseArea {
                                id: chipMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.selectChip(chip.modelData.id)
                            }
                        }
                    }
                }
            }

            // ── Content ────────────────────────────────────────────
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                // Clipboard history list
                ListView {
                    id: clipList
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.right: win.showClipPreview ? clipPreview.left : parent.right
                    anchors.rightMargin: 7
                    visible: win.activeTab === "clipboard"
                    model: win.clipItems
                    spacing: 0
                    clip: true
                    interactive: true
                    boundsBehavior: Flickable.StopAtBounds
                    focus: false

                    delegate: Item {
                        id: clipRow
                        required property var modelData
                        required property int index
                        readonly property bool selected: win.selectedClip === clipRow.index

                        width: clipList.width
                        height: 64

                        Rectangle {
                            id: clipRowBg
                            anchors.fill: parent
                            anchors.leftMargin: 3
                            anchors.rightMargin: 3
                            anchors.topMargin: 2
                            anchors.bottomMargin: 2
                            radius: 10
                            color: clipRow.selected ? Qt.alpha(Theme.accent, 0.14) : (rowMouse.containsMouse ? Theme.controlBgHover : "transparent")
                            border.width: 1
                            border.color: clipRow.selected ? Qt.alpha(Theme.accent, 0.38) : "transparent"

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

                        Rectangle {
                            width: 2
                            height: 26
                            anchors.left: parent.left
                            anchors.leftMargin: 5
                            anchors.verticalCenter: parent.verticalCenter
                            radius: 1
                            color: Theme.accent
                            opacity: clipRow.selected ? 1 : 0

                            Behavior on opacity {
                                NumberAnimation {
                                    duration: Theme.durHover
                                }
                            }
                        }

                        ClippingRectangle {
                            id: kindTile
                            anchors.left: parent.left
                            anchors.leftMargin: 14
                            anchors.verticalCenter: parent.verticalCenter
                            width: 40
                            height: 40
                            radius: 10
                            color: clipRow.selected ? Qt.alpha(Theme.accent, 0.16) : Qt.alpha(Theme.accent, 0.08)

                            Image {
                                id: clipImage
                                anchors.fill: parent
                                visible: clipRow.modelData.kind === "image"
                                source: clipRow.modelData.kind === "image" ? Clipboard.fileUrl(clipRow.modelData.imagePath) : ""
                                sourceSize.width: 96
                                sourceSize.height: 96
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                                smooth: true
                                opacity: status === Image.Ready ? 1 : 0
                            }

                            IconText {
                                anchors.centerIn: parent
                                visible: clipRow.modelData.kind === "text" || (clipRow.modelData.kind === "image" && clipImage.status !== Image.Ready)
                                text: clipRow.modelData.kind === "image" ? "image" : "subject"
                                font.pixelSize: 19
                                fill: 0
                                color: clipRow.selected ? Theme.accent : Theme.subtextSoft
                            }
                        }

                        Column {
                            anchors.left: kindTile.right
                            anchors.leftMargin: 11
                            anchors.right: deleteButton.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 3

                            Text {
                                width: parent.width
                                text: clipRow.modelData.preview || ""
                                color: clipRow.selected ? Theme.accent : Theme.textSoft
                                font.family: Theme.mono
                                font.pixelSize: 12
                                font.weight: clipRow.selected ? Font.Medium : Font.Normal
                                elide: Text.ElideRight
                                renderType: Text.NativeRendering

                                Behavior on color {
                                    ColorAnimation {
                                        duration: Theme.durHover
                                    }
                                }
                            }

                            Text {
                                width: parent.width
                                text: Clipboard.itemMeta(clipRow.modelData)
                                color: Qt.alpha(Theme.subtext, 0.85)
                                font.family: Theme.mono
                                font.pixelSize: 9
                                elide: Text.ElideRight
                                renderType: Text.NativeRendering
                            }
                        }

                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.copyClipboardIndex(clipRow.index)
                        }

                        Item {
                            id: deleteButton
                            anchors.right: parent.right
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            width: 28
                            height: 28

                            Rectangle {
                                anchors.fill: parent
                                radius: 8
                                color: deleteMouse.containsMouse ? Qt.alpha(Theme.urgent, 0.16) : "transparent"

                                Behavior on color {
                                    ColorAnimation {
                                        duration: Theme.durHover
                                    }
                                }
                            }

                            IconText {
                                anchors.centerIn: parent
                                text: "delete"
                                font.pixelSize: 15
                                fill: 0
                                color: deleteMouse.containsMouse ? Theme.urgent : Qt.alpha(Theme.subtext, 0.7)

                                Behavior on color {
                                    ColorAnimation {
                                        duration: Theme.durHover
                                    }
                                }
                            }

                            MouseArea {
                                id: deleteMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.deleteClipboardIndex(clipRow.index)
                            }
                        }
                    }
                }

                // Thin scroll indicator when the list overflows.
                Rectangle {
                    visible: win.activeTab === "clipboard" && clipList.contentHeight > clipList.height + 1
                    z: 5
                    width: 3
                    radius: 1.5
                    color: Qt.alpha(Theme.accent, 0.45)
                    height: Math.max(24, clipList.height * clipList.height / Math.max(1, clipList.contentHeight))
                    x: clipList.width + 2
                    y: (clipList.height - height) * Math.max(0, Math.min(1, clipList.contentY / Math.max(1, clipList.contentHeight - clipList.height)))
                }

                // Preview pane for the selected clipboard item.
                Rectangle {
                    id: clipPreview
                    readonly property var previewItem: win.selectedClipItem
                    readonly property bool isImage: clipPreview.previewItem !== null && clipPreview.previewItem.kind === "image"
                    readonly property bool isText: clipPreview.previewItem !== null && clipPreview.previewItem.kind === "text"
                    readonly property string imageSource: clipPreview.isImage && clipPreview.previewItem ? Clipboard.fileUrl(clipPreview.previewItem.imagePath) : ""

                    onPreviewItemChanged: Qt.callLater(win.syncPreviewImageRatio)

                    visible: win.showClipPreview
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: win.previewWidth
                    radius: 12
                    color: Theme.fieldBg
                    border.width: 1
                    border.color: Qt.alpha(Theme.accent, 0.16)
                    clip: true

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Item {
                                Layout.preferredWidth: 18
                                Layout.preferredHeight: 18

                                IconText {
                                    anchors.centerIn: parent
                                    text: clipPreview.isImage ? "image" : "subject"
                                    font.pixelSize: 13
                                    fill: 0
                                    color: Theme.accent
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: "PREVIEW"
                                color: Qt.alpha(Theme.subtext, 0.85)
                                font.family: Theme.mono
                                font.pixelSize: 9
                                font.bold: true
                                font.letterSpacing: 0.8
                                renderType: Text.NativeRendering
                            }

                            Text {
                                visible: clipPreview.previewItem !== null
                                text: clipPreview.isImage ? "IMAGE" : "TEXT"
                                color: Qt.alpha(Theme.subtext, 0.55)
                                font.family: Theme.mono
                                font.pixelSize: 9
                                font.letterSpacing: 0.6
                                renderType: Text.NativeRendering
                            }
                        }

                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: false
                            Layout.preferredHeight: win.previewStageHeight

                            // Image preview stage
                            Rectangle {
                                id: imageStage
                                anchors.fill: parent
                                visible: clipPreview.isImage
                                radius: 10
                                color: Qt.alpha(Theme.bg, 0.55)
                                border.width: 1
                                border.color: Qt.alpha(Theme.accent, 0.12)
                                clip: true

                                Image {
                                    id: previewImage
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    visible: clipPreview.isImage && previewImage.status === Image.Ready
                                    source: clipPreview.imageSource
                                    sourceSize.width: Math.max(1, Math.round(win.previewWidth * 2))
                                    sourceSize.height: Math.max(1, Math.round(win.maxContentHeight * 2))
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                    cache: true
                                    smooth: true

                                    onStatusChanged: Qt.callLater(win.syncPreviewImageRatio)
                                    onImplicitWidthChanged: win.syncPreviewImageRatio()
                                    onImplicitHeightChanged: win.syncPreviewImageRatio()
                                    onSourceChanged: Qt.callLater(win.syncPreviewImageRatio)
                                }

                                Column {
                                    anchors.centerIn: parent
                                    width: Math.max(40, parent.width - 32)
                                    spacing: 7
                                    visible: clipPreview.isImage && clipPreview.imageSource.length > 0 && previewImage.status !== Image.Ready && previewImage.status !== Image.Error

                                    Item {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: 28
                                        height: 28

                                        IconText {
                                            anchors.centerIn: parent
                                            text: "hourglass_top"
                                            font.pixelSize: 25
                                            fill: 0
                                            color: Qt.alpha(Theme.subtext, 0.55)
                                        }
                                    }

                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: "Loading preview…"
                                        color: Qt.alpha(Theme.subtext, 0.8)
                                        font.family: Theme.mono
                                        font.pixelSize: 10
                                        renderType: Text.NativeRendering
                                    }
                                }

                                Column {
                                    anchors.centerIn: parent
                                    width: Math.max(40, parent.width - 32)
                                    spacing: 7
                                    visible: clipPreview.isImage && (clipPreview.imageSource.length === 0 || previewImage.status === Image.Error)

                                    Item {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: 30
                                        height: 30

                                        IconText {
                                            anchors.centerIn: parent
                                            text: "broken_image"
                                            font.pixelSize: 27
                                            fill: 0
                                            color: Qt.alpha(Theme.urgent, 0.8)
                                        }
                                    }

                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: clipPreview.imageSource.length === 0 ? "Image file unavailable" : "Unable to preview image"
                                        color: Theme.textSoft
                                        font.family: Theme.mono
                                        font.pixelSize: 11
                                        font.weight: Font.Medium
                                        renderType: Text.NativeRendering
                                    }

                                    Text {
                                        width: parent.width
                                        horizontalAlignment: Text.AlignHCenter
                                        text: clipPreview.imageSource.length === 0 ? "No saved file path for this entry." : "The file may be missing or corrupted."
                                        color: Qt.alpha(Theme.subtext, 0.7)
                                        font.family: Theme.mono
                                        font.pixelSize: 9
                                        wrapMode: Text.WordWrap
                                        renderType: Text.NativeRendering
                                    }
                                }
                            }

                            // Text preview stage
                            Rectangle {
                                id: textStage
                                anchors.fill: parent
                                visible: clipPreview.isText
                                radius: 10
                                color: Qt.alpha(Theme.bg, 0.35)
                                border.width: 1
                                border.color: Qt.alpha(Theme.accent, 0.12)
                                clip: true

                                Flickable {
                                    id: textFlick
                                    anchors.fill: parent
                                    anchors.margins: 11
                                    clip: true
                                    contentWidth: width
                                    contentHeight: textBody.implicitHeight + 4
                                    interactive: contentHeight > height
                                    boundsBehavior: Flickable.StopAtBounds
                                    flickableDirection: Flickable.VerticalFlick

                                    Text {
                                        id: textBody
                                        width: textFlick.width - 6
                                        text: clipPreview.isText && clipPreview.previewItem ? clipPreview.previewItem.text : ""
                                        color: Theme.textSoft
                                        font.family: Theme.mono
                                        font.pixelSize: 12
                                        lineHeight: 1.35
                                        wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                                        textFormat: Text.PlainText
                                        renderType: Text.NativeRendering
                                    }
                                }

                                Rectangle {
                                    visible: textFlick.contentHeight > textFlick.height + 1
                                    width: 3
                                    radius: 1.5
                                    color: Qt.alpha(Theme.accent, 0.45)
                                    height: Math.max(20, textFlick.height * textFlick.height / Math.max(1, textFlick.contentHeight))
                                    x: textStage.width - 6
                                    y: 11 + (textFlick.height - height) * Math.max(0, Math.min(1, textFlick.contentY / Math.max(1, textFlick.contentHeight - textFlick.height)))
                                }
                            }

                            Column {
                                anchors.centerIn: parent
                                width: Math.max(40, parent.width - 32)
                                spacing: 7
                                visible: clipPreview.previewItem === null

                                Item {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: 28
                                    height: 28

                                    IconText {
                                        anchors.centerIn: parent
                                        text: "ads_click"
                                        font.pixelSize: 25
                                        fill: 0
                                        color: Qt.alpha(Theme.subtext, 0.55)
                                    }
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "Select an item to preview"
                                    color: Qt.alpha(Theme.subtext, 0.8)
                                    font.family: Theme.mono
                                    font.pixelSize: 10
                                    renderType: Text.NativeRendering
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            visible: clipPreview.previewItem !== null
                            text: clipPreview.previewItem !== null ? Clipboard.itemMeta(clipPreview.previewItem) : ""
                            color: Qt.alpha(Theme.subtext, 0.7)
                            font.family: Theme.mono
                            font.pixelSize: 9
                            elide: Text.ElideRight
                            renderType: Text.NativeRendering
                        }
                    }
                }

                // Clipboard empty state
                Column {
                    anchors.centerIn: parent
                    width: parent.width - 48
                    visible: win.activeTab === "clipboard" && win.clipItems.length === 0
                    spacing: 6

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: win.query.length > 0 || win.clipboardFilter !== "all" ? "search_off" : "content_paste"
                        color: Qt.alpha(Theme.subtext, 0.55)
                        font.family: Theme.material
                        font.pixelSize: 30
                        renderType: Text.QtRendering
                        font.variableAxes: ({
                                "FILL": 0
                            })
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: {
                            if (win.query.length > 0)
                                return "No clipboard items found";
                            if (win.clipboardFilter === "image" && Clipboard.history.length > 0)
                                return "No images in history";
                            if (win.clipboardFilter === "text" && Clipboard.history.length > 0)
                                return "No text in history";
                            return "Clipboard history is empty";
                        }
                        color: Theme.textSoft
                        font.family: Theme.mono
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        renderType: Text.NativeRendering
                    }

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: {
                            if (win.query.length > 0)
                                return "No items match \"" + win.query + "\"";
                            if (Clipboard.history.length > 0)
                                return "Try another filter or copy something new";
                            return "Copy text or an image and it will appear here.";
                        }
                        color: Qt.alpha(Theme.subtext, 0.75)
                        font.family: Theme.mono
                        font.pixelSize: 10
                        wrapMode: Text.WordWrap
                        renderType: Text.NativeRendering
                    }
                }

                // Emoji grid
                GridView {
                    id: emojiGrid
                    anchors.fill: parent
                    anchors.rightMargin: 7
                    visible: win.activeTab === "emoji"
                    model: win.emojiItems
                    clip: true
                    interactive: true
                    boundsBehavior: Flickable.StopAtBounds
                    focus: false
                    cellWidth: Math.floor(width / win.emojiColumns)
                    cellHeight: 50

                    delegate: Item {
                        id: emojiCell
                        required property var modelData
                        required property int index
                        readonly property bool selected: win.selectedEmoji === emojiCell.index

                        width: emojiGrid.cellWidth
                        height: emojiGrid.cellHeight

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 2
                            radius: 10
                            color: emojiCell.selected ? Qt.alpha(Theme.accent, 0.18) : (emojiMouse.containsMouse ? Theme.controlBgHover : "transparent")
                            border.width: 1
                            border.color: emojiCell.selected ? Qt.alpha(Theme.accent, 0.5) : (emojiMouse.containsMouse ? Qt.alpha(Theme.accent, 0.22) : "transparent")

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

                            Text {
                                anchors.centerIn: parent
                                text: emojiCell.modelData.emoji
                                font.family: Theme.emoji
                                font.pixelSize: 25
                                renderType: Text.QtRendering
                            }
                        }

                        MouseArea {
                            id: emojiMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.copyEmojiIndex(emojiCell.index)
                        }
                    }
                }

                // Thin scroll indicator when the grid overflows.
                Rectangle {
                    visible: win.activeTab === "emoji" && emojiGrid.contentHeight > emojiGrid.height + 1
                    z: 5
                    width: 3
                    radius: 1.5
                    color: Qt.alpha(Theme.accent, 0.45)
                    height: Math.max(24, emojiGrid.height * emojiGrid.height / Math.max(1, emojiGrid.contentHeight))
                    x: emojiGrid.width + 2
                    y: (emojiGrid.height - height) * Math.max(0, Math.min(1, emojiGrid.contentY / Math.max(1, emojiGrid.contentHeight - emojiGrid.height)))
                }

                // Emoji empty state
                Column {
                    anchors.centerIn: parent
                    width: parent.width - 48
                    visible: win.activeTab === "emoji" && win.emojiItems.length === 0
                    spacing: 6

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: !Clipboard.emojisReady ? "hourglass_top" : (win.emojiCategory === "recent" && win.query.length === 0 ? "history" : "search_off")
                        color: Qt.alpha(Theme.subtext, 0.55)
                        font.family: Theme.material
                        font.pixelSize: 30
                        renderType: Text.QtRendering
                        font.variableAxes: ({
                                "FILL": 0
                            })
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: {
                            if (!Clipboard.emojisReady)
                                return "Loading emoji…";
                            if (win.query.length > 0)
                                return "No emoji found";
                            if (win.emojiCategory === "recent")
                                return "No recent emoji yet";
                            return "No emoji in this category";
                        }
                        color: Theme.textSoft
                        font.family: Theme.mono
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        renderType: Text.NativeRendering
                    }

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: {
                            if (!Clipboard.emojisReady)
                                return "Reading the local emoji collection";
                            if (win.query.length > 0)
                                return "Try a name like \"heart\" or a keyword like \"happy\"";
                            if (win.emojiCategory === "recent")
                                return "Pick an emoji and it will show up here.";
                            return "Switch category or try another search";
                        }
                        color: Qt.alpha(Theme.subtext, 0.75)
                        font.family: Theme.mono
                        font.pixelSize: 10
                        wrapMode: Text.WordWrap
                        renderType: Text.NativeRendering
                    }
                }
            }

            // ── Footer ─────────────────────────────────────────────
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 20

                RowLayout {
                    anchors.fill: parent
                    anchors.topMargin: 4
                    anchors.leftMargin: 2
                    anchors.rightMargin: 2
                    spacing: 10

                    Text {
                        Layout.fillWidth: true
                        text: win.footerHint
                        color: Qt.alpha(Theme.subtext, 0.55)
                        font.family: Theme.mono
                        font.pixelSize: 9
                        elide: Text.ElideRight
                        renderType: Text.NativeRendering
                    }

                    Row {
                        spacing: 5

                        Text {
                            visible: win.activeTab === "emoji" && win.selectedEmojiItem !== null
                            anchors.verticalCenter: parent.verticalCenter
                            text: win.selectedEmojiItem !== null ? win.selectedEmojiItem.emoji : ""
                            font.family: Theme.emoji
                            font.pixelSize: 14
                        }

                        Text {
                            visible: win.activeTab === "emoji" && win.selectedEmojiItem !== null
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(implicitWidth, 170)
                            text: win.selectedEmojiItem !== null ? win.selectedEmojiItem.name : ""
                            color: Qt.alpha(Theme.subtext, 0.6)
                            font.family: Theme.mono
                            font.pixelSize: 9
                            elide: Text.ElideRight
                            renderType: Text.NativeRendering
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: {
                                if (win.activeTab === "clipboard") {
                                    if (win.clipItems.length === Clipboard.history.length)
                                        return Clipboard.history.length + " ITEMS";
                                    return win.clipItems.length + " / " + Clipboard.history.length + " ITEMS";
                                }
                                return win.emojiItems.length + " EMOJI";
                            }
                            color: Qt.alpha(Theme.subtext, 0.55)
                            font.family: Theme.mono
                            font.pixelSize: 9
                            font.bold: true
                            font.letterSpacing: 0.6
                            renderType: Text.NativeRendering
                        }
                    }
                }
            }
        }
    }
}
