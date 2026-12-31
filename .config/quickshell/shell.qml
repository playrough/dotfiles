import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import qs.widgets
import qs.components
import qs.theme
import qs.services
import "modules/osd"
import "modules/notifications"
import "modules/network"
import "modules/bluetooth"
import "modules/audio"
import "modules/power"
import "modules/battery"
import "modules/brightness"
import "modules/dashboard"
import "modules/launcher"
import "modules/wallpaper"
import "modules/logout"
import "modules/lock"
import "modules/cheatsheet"
import "modules/mediaview"

ShellRoot {
    id: shell

    property bool osdArmed: false

    QtObject {
        id: panelController

        property var barMap: ({})
        property var prewarmQueue: []
        property var prewarmPanel: null
        property int prewarmTabIndex: 0
        property string prewarmSavedTab: "performance"

        function registerBar(bar) {
            if (!bar || !bar.barScreen || !bar.barScreen.name)
                return;
            var key = bar.barScreen.name;
            if (barMap[key] === bar)
                return;
            var next = {};
            for (var k in barMap)
                next[k] = barMap[k];
            next[key] = bar;
            barMap = next;
        }

        function unregisterBar(bar) {
            var next = {};
            var changed = false;
            for (var k in barMap) {
                if (barMap[k] === bar) {
                    changed = true;
                    continue;
                }
                next[k] = barMap[k];
            }
            if (changed)
                barMap = next;
        }

        function barForScreen(name) {
            return name && barMap[name] ? barMap[name] : null;
        }

        function screenByName(name) {
            var screens = Quickshell.screens || [];
            for (var i = 0; i < screens.length; i++) {
                if (screens[i].name === name)
                    return screens[i];
            }
            return null;
        }

        function focusedScreen() {
            var screens = Quickshell.screens || [];
            if (screens.length === 0)
                return null;
            var name = Workspace.focusedScreenName;
            for (var i = 0; i < screens.length; i++) {
                if (screens[i].name === name)
                    return screens[i];
            }
            return screens[0];
        }

        function resolvePanel(name) {
            var key = String(name || "").trim().toLowerCase();
            if (key === "notifications")
                return { group: "notifications", tab: "" };
            if (key === "network")
                return { group: "network", tab: "" };
            if (key === "bluetooth")
                return { group: "bluetooth", tab: "" };
            if (key === "volume" || key === "audio")
                return { group: "audio", tab: "" };
            if (key === "brightness")
                return { group: "brightness", tab: "" };
            if (key === "power")
                return { group: "power", tab: "" };
            if (key === "battery")
                return { group: "battery", tab: "" };
            if (key === "dashboard" || key === "performance" || key === "cpu" || key === "memory")
                return { group: "dashboard", tab: "performance" };
            if (key === "calendar" || key === "clock")
                return { group: "dashboard", tab: "calendar" };
            if (key === "media")
                return { group: "dashboard", tab: "media" };
            if (key === "launcher" || key === "apps")
                return { group: "launcher", tab: "" };
            if (key === "wallpaper" || key === "background")
                return { group: "wallpaper", tab: "" };
            if (key === "logout" || key === "session")
                return { group: "logout", tab: "" };
            return null;
        }

        function panelFor(group) {
            if (group === "notifications")
                return notificationPanel;
            if (group === "network")
                return networkPanel;
            if (group === "bluetooth")
                return bluetoothPanel;
            if (group === "audio")
                return audioPanel;
            if (group === "power")
                return powerPanel;
            if (group === "battery")
                return batteryPanel;
            if (group === "brightness")
                return brightnessPanel;
            if (group === "dashboard")
                return dashboardPanel;
            if (group === "launcher")
                return launcherPanel;
            if (group === "wallpaper")
                return wallpaperPanel;
            if (group === "logout")
                return logoutPanel;
            return null;
        }

        function panelList() {
            return [
                notificationPanel,
                networkPanel,
                bluetoothPanel,
                audioPanel,
                powerPanel,
                batteryPanel,
                brightnessPanel,
                dashboardPanel,
                launcherPanel,
                wallpaperPanel,
                logoutPanel
            ];
        }

        function primeClosedPanels() {
            var target = focusedScreen();
            if (!target)
                return;
            var panels = panelList();
            for (var i = 0; i < panels.length; i++) {
                var panel = panels[i];
                if (!panel || panel.open || panel.reveal > 0.001)
                    continue;
                if (!panel.screen || panel.screen.name !== target.name)
                    panel.screen = target;
            }
        }

        function anyPanelOpen() {
            var panels = panelList();
            for (var i = 0; i < panels.length; i++) {
                if (panels[i] && panels[i].open)
                    return true;
            }
            return false;
        }

        function startPrewarm() {
            if (prewarmPanel || prewarmQueue.length > 0)
                return;
            primeClosedPanels();
            if (anyPanelOpen()) {
                prewarmStartTimer.restart();
                return;
            }
            var order = [
                wallpaperPanel,
                launcherPanel,
                networkPanel,
                bluetoothPanel,
                dashboardPanel,
                logoutPanel,
                audioPanel,
                notificationPanel,
                batteryPanel,
                brightnessPanel,
                powerPanel
            ];
            var queue = [];
            for (var i = 0; i < order.length; i++) {
                var panel = order[i];
                if (panel && !panel.open && !panel.prewarmed)
                    queue.push(panel);
            }
            prewarmQueue = queue;
            if (prewarmQueue.length > 0)
                stepPrewarm();
        }

        function stepPrewarm() {
            if (prewarmPanel)
                return;
            if (anyPanelOpen()) {
                abortPrewarm(1400);
                return;
            }
            var panel = null;
            while (prewarmQueue.length > 0) {
                var next = prewarmQueue.shift();
                if (next && !next.open && !next.prewarmed) {
                    panel = next;
                    break;
                }
            }
            if (!panel)
                return;
            prewarmPanel = panel;
            if (panel.activeTab !== undefined) {
                prewarmSavedTab = panel.activeTab;
                prewarmTabIndex = 0;
                panel.activeTab = "performance";
            }
            panel.prewarm = true;
            prewarmStepTimer.interval = panel.activeTab !== undefined ? 80 : 60;
            prewarmStepTimer.restart();
        }

        function advancePrewarm() {
            if (!prewarmPanel)
                return;
            if (anyPanelOpen()) {
                abortPrewarm(1400);
                return;
            }
            if (prewarmPanel.activeTab !== undefined && prewarmTabIndex < 2) {
                prewarmTabIndex += 1;
                prewarmPanel.activeTab = prewarmTabIndex === 1 ? "calendar" : "media";
                prewarmStepTimer.restart();
                return;
            }
            finishPrewarm();
            if (prewarmQueue.length > 0)
                stepPrewarm();
        }

        function finishPrewarm() {
            if (!prewarmPanel)
                return;
            var panel = prewarmPanel;
            if (panel.activeTab !== undefined)
                panel.activeTab = prewarmSavedTab;
            panel.prewarm = false;
            panel.prewarmed = true;
            prewarmPanel = null;
            prewarmStepTimer.stop();
        }

        function abortPrewarm(delay) {
            var panel = prewarmPanel;
            if (panel) {
                if (panel.activeTab !== undefined)
                    panel.activeTab = prewarmSavedTab;
                panel.prewarm = false;
            }
            prewarmPanel = null;
            prewarmQueue = [];
            prewarmStepTimer.stop();
            if (delay > 0)
                prewarmStartTimer.restart();
        }

        function closePanels(except) {
            if (except !== "notifications")
                notificationPanel.close();
            if (except !== "network")
                networkPanel.close();
            if (except !== "bluetooth")
                bluetoothPanel.close();
            if (except !== "audio")
                audioPanel.close();
            if (except !== "power")
                powerPanel.close();
            if (except !== "battery")
                batteryPanel.close();
            if (except !== "brightness")
                brightnessPanel.close();
            if (except !== "dashboard")
                dashboardPanel.close();
            if (except !== "launcher")
                launcherPanel.close();
            if (except !== "wallpaper")
                wallpaperPanel.close();
            if (except !== "logout")
                logoutPanel.close();
        }

        function closePanel(name) {
            var spec = resolvePanel(name);
            if (!spec)
                return false;
            panelFor(spec.group).close();
            return true;
        }

        function setPanel(name, owner, centered, toggleMode, sourceBar) {
            var spec = resolvePanel(name);
            if (!spec)
                return false;

            var panel = panelFor(spec.group);
            if (!panel)
                return false;

            if (prewarmPanel || prewarmQueue.length > 0)
                abortPrewarm(1400);

            var targetBar = null;
            var targetScreen = null;

            if (centered === true) {
                targetScreen = focusedScreen();
                targetBar = targetScreen ? barForScreen(targetScreen.name) : null;
            } else if (sourceBar && sourceBar.barScreen) {
                targetBar = sourceBar;
                targetScreen = sourceBar.barScreen;
            } else {
                targetScreen = focusedScreen();
                targetBar = targetScreen ? barForScreen(targetScreen.name) : null;
            }

            var screenChanged = targetScreen && (!panel.screen || panel.screen.name !== targetScreen.name);
            var sameTarget = panel.open && !screenChanged && (spec.group !== "dashboard" || panel.activeTab === spec.tab);
            if (toggleMode && sameTarget) {
                panel.close();
                return true;
            }

            closePanels(spec.group);

            if (panel.open && screenChanged)
                panel.close();

            if (targetScreen)
                panel.screen = targetScreen;
            panel.centered = centered === true;
            panel.barWindow = targetBar;

            if (spec.group === "dashboard") {
                panel.activeTab = spec.tab;
                panel.open = true;
                return true;
            }

            if (!panel.open) {
                panel.toggle(centered === true ? null : owner);
            } else if (!centered && owner) {
                var p = owner.mapToItem(null, owner.width / 2, 0);
                panel.anchorX = p.x;
            }
            return true;
        }

        function togglePanel(name, owner, sourceBar) {
            return setPanel(name, owner, false, true, sourceBar);
        }

        function togglePanelCentered(name) {
            return setPanel(name, null, true, true, null);
        }

        function openPanel(name, owner, sourceBar) {
            return setPanel(name, owner, false, false, sourceBar);
        }

        function openPanelCentered(name) {
            return setPanel(name, null, true, false, null);
        }

        function validateScreens() {
            var panels = panelList();
            var fallback = focusedScreen();
            for (var i = 0; i < panels.length; i++) {
                var panel = panels[i];
                if (!panel)
                    continue;

                var screenMissing = panel.screen && !screenByName(panel.screen.name);
                if (screenMissing) {
                    if (panel.open)
                        panel.close();
                    panel.barWindow = null;
                    if (fallback)
                        panel.screen = fallback;
                    continue;
                }

                if (panel.barWindow && panel.barWindow.barScreen && !screenByName(panel.barWindow.barScreen.name)) {
                    panel.barWindow = fallback ? barForScreen(fallback.name) : null;
                }
            }
            primeClosedPanels();
        }
    }

    Component.onCompleted: panelController.primeClosedPanels()

    Timer {
        id: prewarmStartTimer
        interval: 1600
        repeat: false
        running: true
        onTriggered: panelController.startPrewarm()
    }

    Timer {
        id: prewarmStepTimer
        interval: 60
        repeat: false
        onTriggered: panelController.advancePrewarm()
    }

    Timer {
        interval: 1000
        running: true
        repeat: false
        onTriggered: shell.osdArmed = true
    }

    Connections {
        target: Workspace

        function onFocusedScreenNameChanged() {
            panelController.primeClosedPanels();
        }
    }

    Connections {
        target: Audio
        function onVolumeChanged() {
            if (shell.osdArmed && Audio.ready)
                Osd.showVolume(Audio.volume, Audio.muted);
        }
        function onMutedChanged() {
            if (shell.osdArmed && Audio.ready)
                Osd.showVolume(Audio.volume, Audio.muted);
        }
        function onMicVolumeChanged() {
            if (shell.osdArmed && Audio.micReady)
                Osd.showMicVolume(Audio.micVolume, Audio.micMuted);
        }
        function onMicMutedChanged() {
            if (shell.osdArmed && Audio.micReady)
                Osd.showMicVolume(Audio.micVolume, Audio.micMuted);
        }
    }

    Connections {
        target: Brightness
        function onPercentChanged() {
            if (shell.osdArmed && Brightness.available)
                Osd.showBrightness(Brightness.percent);
        }
    }

    Connections {
        target: KeyboardBacklight
        function onPercentChanged() {
            if (shell.osdArmed && KeyboardBacklight.available)
                Osd.showKeyboardBrightness(KeyboardBacklight.percent);
        }
    }

    Connections {
        target: Network
        function onWifiEnabledChanged() {
            if (shell.osdArmed && Network.hasWifi)
                Osd.showToggle("wifi", Network.wifiEnabled);
        }
    }

    Connections {
        target: Bluetooth
        function onEnabledChanged() {
            if (shell.osdArmed && Bluetooth.available)
                Osd.showToggle("bluetooth", Bluetooth.enabled);
        }
    }

    Connections {
        target: Power
        function onProfileChanged() {
            if (shell.osdArmed && Power.available)
                Osd.showPowerProfile(Power.profileLabel, Power.icon);
        }
    }

    Connections {
        target: Notifications
        function onDndChanged() {
            if (shell.osdArmed)
                Osd.showToggle("dnd", Notifications.dnd);
        }
    }

    Connections {
        target: LockKeys
        function onCapsLockChanged() {
            if (shell.osdArmed)
                Osd.showToggle("capslock", LockKeys.capsLock);
        }
        function onNumLockChanged() {
            if (shell.osdArmed)
                Osd.showToggle("numlock", LockKeys.numLock);
        }
    }

    Connections {
        target: Media
        function onTrackChanged(title, artist) {
            if (shell.osdArmed)
                Osd.showNowPlaying(title, artist);
        }
    }

    Connections {
        target: InputMethodState
        function onSwitched(label, glyph) {
            if (shell.osdArmed && InputMethodState.ready && InputMethodState.available)
                Osd.showInputMethod(label, glyph);
        }
    }

    Variants {
        model: Quickshell.screens

        delegate: TooltipOverlay {
            required property var modelData
            screen: modelData
            activeScreenName: modelData.name
            barWindow: panelController.barForScreen(modelData.name)
        }
    }

    WlSessionLock {
        id: sessionLock
        locked: Lock.locked

        surface: Component {
            LockSurface {}
        }

        onSecureChanged: Lock.secure = sessionLock.secure
    }

    Connections {
        target: Lock

        function onLockedChanged() {
            if (Lock.locked)
                panelController.closePanels("");
        }
    }

    OsdWindow {
        screen: panelController.focusedScreen()
    }

    NotificationPopups {
        screen: panelController.focusedScreen()
    }

    NotificationPanel {
        id: notificationPanel
    }

    NetworkPanel {
        id: networkPanel
    }

    BluetoothPanel {
        id: bluetoothPanel
    }

    PairingPrompt {
        screen: panelController.focusedScreen()
    }

    AudioPanel {
        id: audioPanel
    }

    PowerPanel {
        id: powerPanel
    }

    BatteryPanel {
        id: batteryPanel
    }

    BrightnessPanel {
        id: brightnessPanel
    }

    DashboardPanel {
        id: dashboardPanel
    }

    QuickLauncherPanel {
        id: launcherPanel
    }

    WallpaperPanel {
        id: wallpaperPanel
    }

    LogoutPanel {
        id: logoutPanel
    }

    CheatsheetWindow {
        id: cheatsheetWindow
    }

    MediaVisualizerWindow {
        id: mediaVisualizerWindow
    }

    Variants {
        model: Quickshell.screens

        delegate: Bar {
            required property var modelData
            controller: panelController
            barScreen: modelData
        }
    }

    Connections {
        target: Quickshell
        function onScreensChanged() {
            panelController.validateScreens();
        }
    }

    IpcHandler {
        target: "nshell"

        function panelToggle(name: string): bool {
            return panelController.togglePanelCentered(name);
        }

        function panelOpen(name: string): bool {
            return panelController.openPanelCentered(name);
        }

        function panelClose(name: string): bool {
            return panelController.closePanel(name);
        }

        function panelCloseAll(): void {
            panelController.closePanels("");
        }

        function cheatsheetToggle(): bool {
            return cheatsheetWindow.toggle();
        }

        function cheatsheetOpen(): bool {
            return cheatsheetWindow.openCheatsheet();
        }

        function cheatsheetClose(): bool {
            return cheatsheetWindow.closeCheatsheet();
        }

        function mediaVisualizerToggle(): bool {
            return mediaVisualizerWindow.toggle();
        }

        function mediaVisualizerOpen(): bool {
            return mediaVisualizerWindow.openVisualizer();
        }

        function mediaVisualizerClose(): bool {
            return mediaVisualizerWindow.closeVisualizer();
        }

        function volumeSet(percent: int): void {
            Audio.setVolume(percent);
        }

        function volumeStep(delta: int): void {
            Audio.changeVolume(delta);
        }

        function volumeMuteToggle(): void {
            Audio.toggleMute();
        }

        function micSet(percent: int): void {
            Audio.setMicVolume(percent);
        }

        function micStep(delta: int): void {
            Audio.changeMicVolume(delta);
        }

        function micMuteToggle(): void {
            Audio.toggleMicMute();
        }

        function mediaToggle(): void {
            Media.toggle();
        }

        function mediaNext(): void {
            Media.next();
        }

        function mediaPrevious(): void {
            Media.previous();
        }

        function brightnessSet(percent: int): void {
            Brightness.setPercent(percent);
        }

        function brightnessStep(delta: int): void {
            Brightness.step(delta);
        }

        function wifiToggle(): void {
            Network.toggleWifi();
        }

        function wifiSetEnabled(enabled: bool): void {
            Network.setWifiEnabled(enabled);
        }

        function bluetoothToggle(): void {
            Bluetooth.toggle();
        }

        function bluetoothSetEnabled(enabled: bool): void {
            Bluetooth.setEnabled(enabled);
        }

        function dndToggle(): void {
            Notifications.dnd = !Notifications.dnd;
        }

        function dndSetEnabled(enabled: bool): void {
            Notifications.dnd = enabled === true;
        }

        function powerProfileCycle(): void {
            Power.cycleProfile();
        }

        function powerProfileSet(key: string): bool {
            var value = String(key || "").trim().toLowerCase();
            if (value !== "power-saver" && value !== "balanced" && value !== "performance")
                return false;
            if (!Power.isAvailable(value))
                return false;
            Power.setProfile(value);
            return true;
        }

        function lock(): void {
            Lock.lock();
        }

        function sessionAction(action: string): bool {
            var kind = String(action || "").trim().toLowerCase();
            if (kind === "reboot")
                kind = "restart";
            return Session.runAction(kind);
        }
    }
}
