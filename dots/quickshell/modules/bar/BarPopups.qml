pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import "../notifications"
import "../../panels"
import "../../core"
import "../../panels/settings/SettingsCatalog.js" as Catalog

// Own per-monitor popup instances and coordinate their visibility and anchors.
Scope {
    id: popups

    required property var barWindow
    required property var workspaceLayouts
    required property var commands
    required property var desktop
    required property var dockState
    readonly property alias controlPanel: quickSettings
    readonly property bool historyVisible: notificationCenter.visible
    required property var hub
    required property var scriptMenus
    required property var launcherState
    required property var updates
    required property var vpn
    required property var bluetooth
    required property var capture
    required property var recorder

    function openUniversal(query="") {
        hidePanels([quickSettings,notificationCenter,powerMenu,themePopup,trayMenu,cpuPopup, ramPopup, diskPopup, networkPopup,batteryPopup, bluetoothPopup]);
        appLauncher.requestedMode="all";appLauncher.opened=true;
        Qt.callLater(()=>appLauncher.setMode("all",query));
    }
    function toggleDeepinLauncher() {
        const was=deepinStart.opened;
        hidePanels([appLauncher,windowSwitcher,shortcutGuide,quickSettings,notificationCenter,powerMenu,themePopup,trayMenu,cpuPopup, ramPopup, diskPopup, networkPopup,batteryPopup, bluetoothPopup]);
        deepinStart.opened=!was;
    }
    DeepinLauncher {
        id:deepinStart;barWindow:popups.barWindow;state:popups.launcherState;desktop:popups.desktop
        onUniversalRequested:query=>popups.openUniversal(query)
        onPowerRequested:popups.togglePower()
    }
    DeepinCalendarPopup {
        id:deepinCalendar;barWindow:popups.barWindow
        onFullViewRequested:{popups.hub.dateTab="notifications";notificationCenter.visible=true;}
    }
    function openColours() {
        desktopSettings.page = "personalization/colors";
        openDesktopSettings();
    }
    function openDesktopSettings() {
        hidePanels([appLauncher,windowSwitcher,shortcutGuide,quickSettings,themePopup,trayMenu,notificationCenter,powerMenu,cpuPopup, ramPopup, diskPopup, networkPopup,batteryPopup, bluetoothPopup]);
        desktopSettings.visible=true;
    }
    DesktopSettings {
        id: desktopSettings
        barWindow: popups.barWindow
        controlProvider: quickSettings
        desktopFiles: popups.commands.desktopFiles
        searchEngines: popups.launcherState.universal.engines
        universal: popups.launcherState.universal
    }
    Connections {
        target: DesktopStyle
        function onStyleNameChanged() {
            popups.hidePanels([appLauncher,windowSwitcher,shortcutGuide,quickSettings,themePopup,trayMenu,notificationCenter,powerMenu,cpuPopup, ramPopup, diskPopup, networkPopup,batteryPopup, bluetoothPopup,taskMenu]);
        }
    }
    function activateControl(id, details) {
        hidePanels([themePopup, trayMenu, cpuPopup, ramPopup, diskPopup, networkPopup, batteryPopup, bluetoothPopup, notificationCenter, powerMenu, appLauncher, windowSwitcher, shortcutGuide]);
        if (details)
            quickSettings.details(id);
        else
            quickSettings.trigger(id);
    }
    function customizeControl(id) {
        hidePanels([themePopup, trayMenu, cpuPopup, ramPopup, diskPopup, networkPopup, batteryPopup, bluetoothPopup, notificationCenter, powerMenu, appLauncher, windowSwitcher, shortcutGuide]);
        quickSettings.openOptions(id);
    }
    function openBarMenu(positionX) {
        hidePanels([appLauncher, windowSwitcher, shortcutGuide, quickSettings, themePopup, trayMenu, archLogoMenu, cpuPopup, ramPopup, diskPopup, networkPopup, batteryPopup, bluetoothPopup, notificationCenter, powerMenu, taskMenu]);
        barSettingsMenu.positionX = positionX;
        barSettingsMenu.visible = true;
    }
    function dismissTaskMenu() {
        taskMenu.visible = false;
    }

    // Preserve each action's closing policy without repeating visibility assignments.
    function hidePanels(panels, keepScriptMenu = false) {
        deepinStart.opened=false;
        deepinCalendar.visible=false;
        barControls.opened = false;
        if (!keepScriptMenu && scriptMenu.opened)
            scriptMenu.cancel();
        updatesPopup.visible = false;
        recordingPopup.visible = false;
        screenRecorderPopup.visible = false;
        updatesMenu.visible = false;
        statsMenu.visible = false;
        clockMenu.visible = false;
        barSettingsMenu.visible = false;
        workspaceNameMenu.visible = false;
        workspaceLayoutMenu.visible = false;
        for (const panel of panels) {
            if (panel === appLauncher)
                appLauncher.opened = false;
            else if (panel === quickSettings || panel === powerMenu)
                panel.shown = false; // animated close; `visible` stays for the exit
            else
                panel.visible = false;
        }
    }
    // Called after the desktop menu closes, retaining the bar as popup anchor.
    function openDesktopAction(action, item) {
        switch (action) {
        case "shortcuts":
            toggleShortcuts();
            break;
        case "launcher":
            windowSwitcher.visible = false;
            toggleLauncher();
            break;
        case "windows":
            appLauncher.opened = false;
            windowSwitcher.visible = !windowSwitcher.visible;
            break;
        case "settings":
            toggleSettingsPanel();
            break;
        case "theme":
            toggleTheme(item);
            break;
        case "system":
            showDetails(false, item);
            break;
        case "power":
            togglePower();
            break;
        case "dock":
            dockState.revealRequested();
            break;
        }
    }
    function openTray(item, positionX) {
        updatesPopup.visible = false;
        updatesMenu.visible = false;
        statsMenu.visible = false;
        clockMenu.visible = false;
        trayMenu.open(item, positionX);
    }
    function openWifi() {
        quickSettings.resetDetails();
        shortcutGuide.visible = false;
        popups.hidePanels([themePopup, trayMenu, cpuPopup, ramPopup, diskPopup, networkPopup, batteryPopup, bluetoothPopup, notificationCenter, powerMenu]);
        quickSettings.shown = true;
        quickSettings.vpnOpen = false;
        quickSettings.mixerOpen = false;
        quickSettings.themeOpen = false;
        quickSettings.languageOpen = false;
        quickSettings.wifiOpen = true;
    }
    function openVpn() {
        quickSettings.resetDetails();
        shortcutGuide.visible = false;
        popups.hidePanels([notificationCenter, powerMenu]);
        quickSettings.shown = true;
        quickSettings.themeOpen = false;
        quickSettings.languageOpen = false;
        quickSettings.wifiOpen = false;
        quickSettings.vpnOpen = true;
    }
    function toggleStatsMenu(item) {
        const wasVisible = statsMenu.visible;
        hidePanels([appLauncher, windowSwitcher, shortcutGuide, quickSettings, themePopup, trayMenu, archLogoMenu, cpuPopup, ramPopup, diskPopup, networkPopup, batteryPopup, bluetoothPopup, notificationCenter, powerMenu, taskMenu]);
        statsMenu.positionX = item.mapToItem(barWindow.contentItem, 0, 0).x;
        statsMenu.visible = !wasVisible;
    }
    // Each metric opens its own popup; anything else (the overview tile) shows the CPU.
    function metricPopup(key) {
        return ({ram: ramPopup, disk: diskPopup, "network-speed": networkPopup})[key] || cpuPopup;
    }
    function toggleBluetooth(item) {
        bluetooth.refresh();
        toggleDetails(bluetoothPopup, item);
    }
    function showDetails(battery, item) {
        toggleDetails(battery ? batteryPopup : metricPopup(item.metricKey), item);
    }
    function toggleClockMenu(item) {
        const wasVisible = clockMenu.visible;
        hidePanels([appLauncher, windowSwitcher, shortcutGuide, quickSettings, themePopup, trayMenu, archLogoMenu, cpuPopup, ramPopup, diskPopup, networkPopup, batteryPopup, bluetoothPopup, notificationCenter, powerMenu, taskMenu]);
        clockMenu.positionX = item.mapToItem(barWindow.contentItem, item.width - clockMenu.implicitWidth, 0).x;
        clockMenu.visible = !wasVisible;
    }
    function toggleCalendar(item) {
        const wasVisible=DesktopStyle.deepin?deepinCalendar.visible:notificationCenter.visible;
        hidePanels([appLauncher,windowSwitcher,shortcutGuide,quickSettings,themePopup,trayMenu,archLogoMenu,cpuPopup, ramPopup, diskPopup, networkPopup,batteryPopup, bluetoothPopup,notificationCenter,powerMenu,taskMenu]);
        if(DesktopStyle.deepin)deepinCalendar.visible=!wasVisible;
        else notificationCenter.visible=!wasVisible;
    }
    // The two halves of the clock. The half of the tab on screen closes the panel;
    // the other half changes the tab and leaves it open.
    function toggleDate(tab) {
        const panel = DesktopStyle.deepin && tab === "calendar" ? deepinCalendar : notificationCenter;
        const open = panel.visible || panel.justDismissed();
        const close = open && (panel === deepinCalendar || popups.hub.dateTab === tab);
        hidePanels([appLauncher, windowSwitcher, shortcutGuide, quickSettings, themePopup, trayMenu, archLogoMenu, cpuPopup, ramPopup, diskPopup, networkPopup, batteryPopup, bluetoothPopup, notificationCenter, powerMenu, taskMenu]);
        if (close)
            return;
        if (panel === notificationCenter)
            popups.hub.dateTab = tab;
        panel.reopen();
    }
    // With the panel open, Hyprland spends a click on the clock on closing the panel: the
    // bar gets no click, only the pointer coming back at once. That is the other half's cue.
    function clockPointed(tab) {
        const shown = deepinCalendar.justDismissed(100) ? "calendar" : notificationCenter.justDismissed(100) ? popups.hub.dateTab : "";
        if (shown && shown !== tab)
            toggleDate(tab);
    }
    function toggleDetails(menu, tile) {
        popups.hidePanels([themePopup, trayMenu]);
        const wasVisible = menu.visible;
        popups.hidePanels([cpuPopup, ramPopup, diskPopup, networkPopup, batteryPopup, bluetoothPopup, quickSettings, notificationCenter, powerMenu]);
        menu.positionX = tile.mapToItem(popups.barWindow.contentItem, tile.width - menu.implicitWidth, 0).x;
        menu.visible = !wasVisible;
    }
    function toggleShortcuts() {
        const wasVisible = shortcutGuide.visible;
        hidePanels([appLauncher, windowSwitcher, quickSettings, themePopup, trayMenu, archLogoMenu, cpuPopup, ramPopup, diskPopup, networkPopup, batteryPopup, bluetoothPopup, notificationCenter, powerMenu, taskMenu]);
        shortcutGuide.visible = !wasVisible;
    }
    function toggleWallpaperPicker() {
        const wasVisible = wallpaperPicker.visible;
        hidePanels([appLauncher, windowSwitcher, shortcutGuide, quickSettings, themePopup, trayMenu, archLogoMenu, cpuPopup, ramPopup, diskPopup, networkPopup, batteryPopup, bluetoothPopup, notificationCenter, powerMenu, taskMenu]);
        wallpaperPicker.visible = !wasVisible;
    }
    function toggleLauncher() {
        if (scriptMenu.opened)
            scriptMenu.cancel();
        updatesPopup.visible = false;
        updatesMenu.visible = false;
        statsMenu.visible = false;
        clockMenu.visible = false;
        shortcutGuide.visible = false;
        appLauncher.requestedMode = "all";
        appLauncher.opened = !appLauncher.opened;
    }
    function setLayoutTriggerHovered(inside) {
        workspaceLayoutMenu.triggerHovered = inside;
    }
    function openWorkspaceLayoutMenu(item) {
        hidePanels([appLauncher, windowSwitcher, shortcutGuide, quickSettings, themePopup, trayMenu, archLogoMenu, cpuPopup, ramPopup, diskPopup, networkPopup, batteryPopup, bluetoothPopup, notificationCenter, powerMenu, taskMenu]);
        workspaceLayoutMenu.positionX = item.mapToItem(barWindow.contentItem, 0, 0).x;
        workspaceLayoutMenu.pinned = false;
        workspaceLayoutMenu.visible = true;
    }
    // From a click: it stays until a choice or a click outside.
    function toggleWorkspaceLayoutMenu(item) {
        const again = workspaceLayoutMenu.visible || workspaceLayoutMenu.justDismissed();
        openWorkspaceLayoutMenu(item);
        workspaceLayoutMenu.pinned = true;
        workspaceLayoutMenu.visible = !again;
    }
    function toggleWorkspaceNameMenu(item) {
        const wasVisible = workspaceNameMenu.visible;
        hidePanels([appLauncher, windowSwitcher, shortcutGuide, quickSettings, themePopup, trayMenu, archLogoMenu, cpuPopup, ramPopup, diskPopup, networkPopup, batteryPopup, bluetoothPopup, notificationCenter, powerMenu, taskMenu]);
        workspaceNameMenu.positionX = item.mapToItem(barWindow.contentItem, 0, 0).x;
        workspaceNameMenu.visible = !wasVisible;
    }
    function toggleLogoMenu(item) {
        shortcutGuide.visible = false;
        const wasVisible = archLogoMenu.visible;
        hidePanels([appLauncher, windowSwitcher, quickSettings, themePopup, trayMenu, cpuPopup, ramPopup, diskPopup, networkPopup, batteryPopup, bluetoothPopup, notificationCenter, powerMenu, taskMenu]);
        archLogoMenu.positionX = item.mapToItem(barWindow.contentItem, 0, 0).x;
        archLogoMenu.visible = !wasVisible;
    }
    function hideForTasks() {
        hidePanels([appLauncher, windowSwitcher, shortcutGuide, quickSettings, themePopup, trayMenu, archLogoMenu, cpuPopup, ramPopup, diskPopup, networkPopup, batteryPopup, bluetoothPopup, powerMenu, taskMenu]);
    }
    function showTasks() {
        hideForTasks();
        notificationCenter.showTasks();
    }
    function toggleNewTask() {
        const open = notificationCenter.composing;
        hideForTasks();
        if (open)
            notificationCenter.visible = false;
        else
            notificationCenter.compose();
    }
    function toggleNotifications() {
        const wasVisible = notificationCenter.visible;
        hidePanels([quickSettings, powerMenu, notificationCenter]);
        if (!wasVisible)
            popups.hub.dateTab = "notifications";
        notificationCenter.visible = !wasVisible;
    }
    function togglePower() {
        shortcutGuide.visible = false;
        const wasVisible = powerMenu.shown;
        popups.hidePanels([appLauncher, windowSwitcher, quickSettings, notificationCenter, themePopup, trayMenu, cpuPopup, ramPopup, diskPopup, networkPopup, batteryPopup, bluetoothPopup, taskMenu]);
        powerMenu.shown = !wasVisible;
    }
    function toggleSettingsPanel() {
        shortcutGuide.visible = false;
        popups.hidePanels([themePopup, trayMenu, cpuPopup, ramPopup, diskPopup, networkPopup, batteryPopup, bluetoothPopup, notificationCenter, powerMenu]);
        const overviewVisible = quickSettings.shown && !quickSettings.detailOpen;
        quickSettings.resetDetails();
        quickSettings.shown = !overviewVisible;
    }
    function toggleTaskMenu(target, positionX) {
        updatesPopup.visible = false;
        updatesMenu.visible = false;
        statsMenu.visible = false;
        clockMenu.visible = false;
        if (taskMenu.visible && taskMenu.target === target) {
            taskMenu.visible = false;
            return;
        }
        taskMenu.target = target;
        taskMenu.positionX = positionX;
        taskMenu.visible = true;
    }
    function toggleUpdatesMenu(item) {
        const wasVisible = updatesMenu.visible;
        hidePanels([appLauncher, windowSwitcher, shortcutGuide, quickSettings, themePopup, trayMenu, archLogoMenu, cpuPopup, ramPopup, diskPopup, networkPopup, batteryPopup, bluetoothPopup, notificationCenter, powerMenu, taskMenu]);
        updatesMenu.positionX = item.mapToItem(barWindow.contentItem, 0, 0).x;
        updatesMenu.visible = !wasVisible;
    }
    function toggleUpdates(item) {
        const wasVisible = updatesPopup.visible;
        hidePanels([appLauncher, windowSwitcher, shortcutGuide, quickSettings, themePopup, trayMenu, archLogoMenu, cpuPopup, ramPopup, diskPopup, networkPopup, batteryPopup, bluetoothPopup, notificationCenter, powerMenu, taskMenu]);
        updatesPopup.positionX = item.mapToItem(barWindow.contentItem, item.width - updatesPopup.implicitWidth, 0).x;
        updatesPopup.visible = !wasVisible;
    }
    function toggleRecording(item) {
        const wasVisible = recordingPopup.visible;
        hidePanels([appLauncher, windowSwitcher, shortcutGuide, quickSettings, themePopup, trayMenu, archLogoMenu, cpuPopup, ramPopup, diskPopup, networkPopup, batteryPopup, bluetoothPopup, notificationCenter, powerMenu, taskMenu]);
        recordingPopup.positionX = item.mapToItem(barWindow.contentItem, item.width - recordingPopup.implicitWidth, 0).x;
        recordingPopup.visible = !wasVisible;
    }
    function toggleScreenRecorder(item) {
        const wasVisible = screenRecorderPopup.visible;
        hidePanels([appLauncher, windowSwitcher, shortcutGuide, quickSettings, themePopup, trayMenu, archLogoMenu, cpuPopup, ramPopup, diskPopup, networkPopup, batteryPopup, bluetoothPopup, notificationCenter, powerMenu, taskMenu]);
        screenRecorderPopup.positionX = item.mapToItem(barWindow.contentItem, item.width - screenRecorderPopup.implicitWidth, 0).x;
        screenRecorderPopup.visible = !wasVisible;
    }
    ScreenRecorderPopup {
        id: screenRecorderPopup
        barWindow: popups.barWindow
        recorder: popups.recorder
    }
    RecordingPopup {
        id: recordingPopup
        barWindow: popups.barWindow
        capture: popups.capture
        desktop: popups.desktop
    }
    UpdatesMenu {
        id: updatesMenu
        barWindow: popups.barWindow
        state: popups.updates
    }
    UpdatesPopup {
        id: updatesPopup
        barWindow: popups.barWindow
        state: popups.updates
    }
    Connections {
        // `qs ipc call updates open`: open the list (or the running upgrade) on the focused monitor.
        target: popups.updates
        function onShowRequested() {
            if (popups.barWindow.isFocused && !updatesPopup.visible)
                popups.toggleUpdates(popups.barWindow.contentItem);
        }
    }
    function toggleTheme(item) {
        shortcutGuide.visible = false;
        popups.hidePanels([quickSettings, notificationCenter, powerMenu, cpuPopup, ramPopup, diskPopup, networkPopup, batteryPopup, bluetoothPopup, trayMenu]);
        themePopup.positionX = item.mapToItem(barWindow.contentItem, 0, 0).x;
        themePopup.visible = !themePopup.visible;
    }

    Connections {
        function onIsFocusedChanged() {
            if (!popups.barWindow.isFocused) {
                popups.hidePanels([appLauncher, windowSwitcher, shortcutGuide, themePopup, trayMenu, archLogoMenu, barSettingsMenu].concat(ControlCenter.drag?.output === popups.barWindow.screen.name ? [] : [quickSettings]));
            }
        }
        function onTaskWorkspaceNameChanged() {
            updatesPopup.visible = false;
            updatesMenu.visible = false;
            statsMenu.visible = false;
            clockMenu.visible = false;
            workspaceLayoutMenu.visible = false;
            workspaceNameMenu.visible = false;
            taskMenu.visible = false;
        }

        target: popups.barWindow
    }
    ShortcutGuide {
        id: shortcutGuide
        barWindow: popups.barWindow
    }
    WallpaperPicker {
        id: wallpaperPicker
        barWindow: popups.barWindow
    }
    BarSettingsMenu {
        id: barSettingsMenu
        barWindow: popups.barWindow
        onSettingsRequested: popups.openDesktopSettings()
        onEditRequested: {
            ControlCenter.editBar();
            // The i3 bar shows its own blocks: they can be moved, but it has no controls to add.
            barControls.opened = !DesktopStyle.i3;
        }
    }
    BarControlGallery {
        id: barControls
        barWindow: popups.barWindow
        provider: quickSettings
    }
    WorkspaceLayoutMenu {
        id: workspaceLayoutMenu
        barWindow: popups.barWindow
        state: popups.workspaceLayouts
    }
    WorkspaceNameMenu {
        id: workspaceNameMenu
        barWindow: popups.barWindow
    }
    ArchLogoMenu {
        id: archLogoMenu

        barWindow: popups.barWindow
        onShortcutsRequested: popups.toggleShortcuts()
    }
    ScriptMenu {
        id: scriptMenu
        barWindow: popups.barWindow
        state: popups.scriptMenus
    }
    Connections {
        target: popups.scriptMenus
        function onRequested(monitor) {
            if (monitor !== popups.barWindow.screen.name)
                return;
            popups.hidePanels([appLauncher, windowSwitcher, shortcutGuide, quickSettings, themePopup, trayMenu, archLogoMenu, cpuPopup, ramPopup, diskPopup, networkPopup, batteryPopup, bluetoothPopup, notificationCenter, powerMenu, taskMenu], true);
        }
    }
    Connections {
        target: popups.launcherState.universal
        function onOpenRequested(mode) {
            if (!popups.barWindow.isFocused)
                return;
            popups.launcherState.universal.pendingOpen = "";
            popups.hidePanels([windowSwitcher, shortcutGuide, quickSettings, themePopup, trayMenu, archLogoMenu, cpuPopup, ramPopup, diskPopup, networkPopup, batteryPopup, bluetoothPopup, notificationCenter, powerMenu, taskMenu]);
            if (appLauncher.opened)
                appLauncher.setMode(mode);
            else {
                appLauncher.requestedMode = mode;
                appLauncher.opened = true;
            }
        }
    }
    Connections {
        target: popups.dockState
        function onLaunchpadRequested(output) {
            if (output !== popups.barWindow.screen.name)
                return;
            const closeApps = appLauncher.opened && appLauncher.mode === "apps";
            popups.hidePanels([windowSwitcher, shortcutGuide, quickSettings, themePopup, trayMenu, archLogoMenu, cpuPopup, ramPopup, diskPopup, networkPopup, batteryPopup, bluetoothPopup, notificationCenter, powerMenu, taskMenu]);
            if (closeApps)
                appLauncher.opened = false;
            else if (appLauncher.opened)
                appLauncher.setMode("apps");
            else {
                appLauncher.requestedMode = "apps";
                appLauncher.opened = true;
            }
        }
    }
    AppLauncher {
        id: appLauncher

        barWindow: popups.barWindow
        dockState: popups.dockState
        resolveIcon: popups.desktop.appIcon
        state: popups.launcherState
        workspaceLayouts: popups.workspaceLayouts
    }
    Connections {
        target: popups.barWindow
        function onIsFocusedChanged() { if (!popups.barWindow.isFocused) appSwitcher.visible=false; }
    }
    AppSwitcher {
        id: appSwitcher
        screen: popups.barWindow.screen
        dockState: popups.dockState
        resolveIcon: popups.desktop.appIcon
        onStateReported: value => popups.commands.appSwitchStatus=value
    }
    Connections {
        target: popups.commands
        function onCycleApps(token, direction, windowMode) {
            if (token === "cancel") { appSwitcher.visible=false; return; }
            if (!appSwitcher.visible && !popups.barWindow.isFocused) return;
            popups.hidePanels([appLauncher, windowSwitcher, quickSettings, shortcutGuide]);
            appSwitcher.cycle(token, direction, windowMode);

            // A short Alt+Tab can release before the IPC opening command arrives.
            if (popups.commands.releasedAppSession === token)
                Qt.callLater(() => appSwitcher.finish(popups.commands.releasedAppRestore));
        }
        function onReleaseApps(token, restore) {
            if (appSwitcher.session === token) appSwitcher.finish(restore);
        }
    }
    WindowSwitcher {
        id: windowSwitcher

        barWindow: popups.barWindow
        resolveIcon: popups.desktop.appIcon
    }
    Connections {
        function onCloseSettings() { desktopSettings.visible=false; quickSettings.shown=false; }
        function onTogglePower() {
            appSwitcher.visible=false;
            if (popups.barWindow.isFocused)
                popups.togglePower();
            else
                powerMenu.shown = false;
        }
        function onToggleWallpaperPicker() {
            appSwitcher.visible=false;
            if (popups.barWindow.isFocused)
                popups.toggleWallpaperPicker();
            else
                wallpaperPicker.visible = false;
        }
        function onToggleShortcuts() {
            appSwitcher.visible=false;
            if (popups.barWindow.isFocused)
                popups.toggleShortcuts();
            else
                shortcutGuide.visible = false;
        }
        function onToggleLauncher() {
            appSwitcher.visible=false;
            if (scriptMenu.opened)
                scriptMenu.cancel();
            updatesPopup.visible = false;
            updatesMenu.visible = false;
            statsMenu.visible = false;
            clockMenu.visible = false;
            shortcutGuide.visible = false;
            windowSwitcher.visible = false;
            if (popups.barWindow.isFocused) {
                appLauncher.requestedMode = "all";
                appLauncher.opened = !appLauncher.opened;
            } else
                appLauncher.opened = false;
        }
        function onToggleStartMenu(){
            if(!popups.barWindow.isFocused){deepinStart.opened=false;return;}
            if(DesktopStyle.deepin)popups.toggleDeepinLauncher();else popups.toggleLauncher();
        }
        function onOpenSettings(page) {
            if (!popups.barWindow.isFocused) return;
            if (page === "desktop" || page.startsWith("desktop-") || page.startsWith("settings")) {
                // desktop-controls/-widget/-bar keep working; "settings:<path>" opens any page.
                const legacy = {"desktop": "personalization", "desktop-controls": "personalization/controls", "desktop-widget": "personalization/desktop", "desktop-bar": "personalization/bar"};
                desktopSettings.page = legacy[page] || Catalog.normalize(page.replace(/^settings:?/, "") || "personalization");
                popups.openDesktopSettings();
                return;
            }
            popups.hidePanels([themePopup, trayMenu, cpuPopup, ramPopup, diskPopup, networkPopup, batteryPopup, bluetoothPopup, notificationCenter, powerMenu]);
            quickSettings.resetDetails();
            quickSettings.shown = true;
            ControlCenter.editing = page === "controls";
            quickSettings.wifiOpen = page === "wifi";
            quickSettings.mixerOpen = page === "audio";
            quickSettings.detailControl = page === "presentation" ? "presentation" : "";
            quickSettings.vpnOpen = false;
            quickSettings.themeOpen = page === "theme";
            quickSettings.languageOpen = page === "language";
        }
        function onToggleSettings() {
            appSwitcher.visible=false;
            shortcutGuide.visible = false;
            if (popups.barWindow.isFocused)
                popups.toggleSettingsPanel();
            else
                quickSettings.shown = false;
        }
        function onToggleBluetooth() {
            if (popups.barWindow.isFocused)
                popups.toggleBluetooth(popups.barWindow.contentItem);
        }
        function onToggleRecording() {
            if (popups.barWindow.isFocused)
                popups.toggleRecording(popups.barWindow.contentItem);
        }
        function onToggleScreenRecorder() {
            if (popups.barWindow.isFocused)
                popups.toggleScreenRecorder(popups.barWindow.contentItem);
        }
        function onToggleWindows() {
            appSwitcher.visible=false;
            if (scriptMenu.opened)
                scriptMenu.cancel();
            updatesPopup.visible = false;
            updatesMenu.visible = false;
            statsMenu.visible = false;
            clockMenu.visible = false;
            shortcutGuide.visible = false;
            appLauncher.opened = false;
            if (popups.barWindow.isFocused)
                windowSwitcher.visible = !windowSwitcher.visible;
            else
                windowSwitcher.visible = false;
        }

        target: popups.commands
    }
    SystemStatsMenu {
        id: statsMenu
        barWindow: popups.barWindow
    }
    CpuPopup {
        id: cpuPopup
        desktop: popups.desktop
        barWindow: popups.barWindow
    }
    RamPopup {
        id: ramPopup
        desktop: popups.desktop
        barWindow: popups.barWindow
    }
    DiskPopup {
        id: diskPopup
        desktop: popups.desktop
        barWindow: popups.barWindow
    }
    NetworkPopup {
        id: networkPopup
        desktop: popups.desktop
        barWindow: popups.barWindow
    }
    BatteryPopup {
        id: batteryPopup
        desktop: popups.desktop
        barWindow: popups.barWindow
    }
    BluetoothPopup {
        id: bluetoothPopup
        bluetooth: popups.bluetooth
        barWindow: popups.barWindow
        onSettingsRequested: {
            popups.hidePanels([bluetoothPopup]);
            Quickshell.execDetached(["bluedevil-wizard"]);
        }
    }
    QuickSettings {
        id: quickSettings

        audioStatus: popups.desktop.audioStatus
        barWindow: popups.barWindow
        hub: popups.hub
        memory: popups.desktop.memory
        desktop: popups.desktop
        launcherState: popups.launcherState
        updates: popups.updates
        recorder: popups.recorder
        sunset: popups.barWindow.sunset
        light: popups.barWindow.light
        vpn: popups.vpn

        onSystemRequested: id => {
            if(id==="search"){popups.openUniversal();return;}
            if(id==="account"){desktopSettings.page="system/account";popups.openDesktopSettings();return;}
            if(id==="colors"){popups.openColours();return;}
            if(id==="clipboard"){
                popups.hidePanels([quickSettings,notificationCenter,powerMenu]);
                appLauncher.requestedMode="clipboard";appLauncher.opened=true;return;
            }
            if (id === "windows") {
                windowSwitcher.visible = true;
                return;
            }
            if (id === "wallpaper") {
                popups.toggleWallpaperPicker();
                return;
            }
            if (id === "clock") {
                popups.toggleCalendar(popups.barWindow.contentItem);
                return;
            }
            if (id === "record") {
                popups.toggleScreenRecorder(popups.barWindow.contentItem);
                return;
            }
            if (id === "updates") {
                popups.toggleUpdates(popups.barWindow.contentItem);
                return;
            }
            const menu = id === "battery" ? batteryPopup : popups.metricPopup(id);
            menu.positionX = popups.barWindow.width - menu.implicitWidth - 12;
            menu.visible = true;
        }
        onPowerRequested: {
            popups.togglePower();
        }
    }
    TaskMenu {
        id: taskMenu

        barWindow: popups.barWindow
        dockState: popups.dockState
    }
    PowerMenu {
        id: powerMenu

        barWindow: popups.barWindow
    }
    ClockMenu {
        id: clockMenu
        barWindow: popups.barWindow
        onSettingsRequested: {
            desktopSettings.page = "system/datetime";
            popups.openDesktopSettings();
        }
    }
    ThemePopup {
        id: themePopup

        barWindow: popups.barWindow
        onSettingsRequested: popups.openColours()
    }
    TrayMenu {
        id: trayMenu

        barWindow: popups.barWindow

        onVisibleChanged: if (visible) {
            popups.hidePanels([themePopup, quickSettings, notificationCenter, powerMenu, cpuPopup, ramPopup, diskPopup, networkPopup, batteryPopup, bluetoothPopup]);
        }
    }
    NotificationCenter {
        id: notificationCenter

        barWindow: popups.barWindow
        hub: popups.hub
    }
}
