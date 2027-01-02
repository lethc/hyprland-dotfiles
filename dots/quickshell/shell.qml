//@ pragma UseQApplication
pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick
import "core"
import "modules/bar"
import "modules/dock"
import "modules/desktop"
import "modules/stage"
import "modules/notifications"
import "modules/screenshot"
import "services"
import "services/TickTickAgenda.js" as Agenda
import "services/DesktopWidgets.js" as Widgets
import "panels"

ShellRoot {
    id: shell
    readonly property alias desktopFiles: desktopFiles

    signal toggleStartMenu()
    signal toggleLauncher
    signal toggleSettings
    signal toggleBluetooth
    signal toggleRecording
    signal toggleScreenRecorder
    signal openSettings(string page)
    signal closeSettings
    signal toggleShortcuts
    signal toggleWallpaperPicker
    signal togglePower
    signal toggleWindows
    signal cycleApps(string token, int direction, bool windowMode)
    signal releaseApps(string token, bool restore)
    property string releasedAppSession: ""
    property bool releasedAppRestore: false
    property var appSwitchStatus: ({})

    HyprlandStartup {
        id: startup
    }

    BarMaterialState {
        enabled: startup.ready
    }

    WindowGeometry {
        enabled: startup.ready && DesktopStyle.skyline
    }

    SnapState {
        id: snap
        enabled: startup.ready
    }

    DesktopState {
        id: desktopState
    }
    StageState {
        id: stageState
        snap: snap
        desktop: desktopState
    }
    MenuState {
        id: scriptMenus
    }
    // Shared application preferences and universal search worker.
    LauncherState {
        id: launcherStore
    }
    DockStackState {
        id: dockStack
    }
    RecentFiles {
        id: recentFiles
    }
    DockState {
        id: dockStore

        launcher: launcherStore
    }
    GlobalMenuState {
        id: globalMenuState
    }
    VpnState {
        id: vpnState
    }
    BluetoothState {
        id: bluetoothState
    }
    AudioCaptureState {
        id: captureState
        announced: screenRecorder.active ? "gpu-screen-recorder" : ""
    }
    ScreenRecorderState {
        id: screenRecorder
    }
    ScreenshotState {
        id: screenshots
    }
    InputShowState {
        id: inputShow
        recorder: screenRecorder
    }
    IdleRecovery {
        enabled: startup.ready
    }
    NetworkState {
        id: networkState
    }
    SunsetState {
        id: sunsetState
    }
    BrightnessState {
        id: brightnessState
        sunset: sunsetState
    }
    OsdState {
        id: osdState
        light: brightnessState
        desktop: desktopState
        sunset: sunsetState
    }
    UpdatesState {
        id: updatesState
    }
    // sudo prompt for the upgrade started from the updates popup or menu.
    LazyLoader {
        active: startup.ready
        UpdatePasswordPrompt {
            updates: updatesState
        }
    }
    TickTickState {
        id: tickTick
        countdownsWanted: desktopFiles.widgetWanted("countdowns")
        doneDays: desktopFiles.widgetWanted("progress") ? 7 : desktopFiles.widgetWanted("today") ? 1 : 0
        habitsWanted: desktopFiles.widgetWanted("habits")
        onRejected: (action, payload) => {
            if (action === "create")
                desktopFiles.taskReturned(payload.title || "");
        }
    }
    FocusState {
        id: focusState
        options: desktopFiles.widgetOptions("focus")
        wanted: desktopFiles.widgetWanted("focus")
    }
    EnglishState {
        id: englishState
        options: desktopFiles.widgetOptions("english")
        wanted: desktopFiles.widgetWanted("english")
    }
    NotificationHub {
        id: notifications
    }
    // ~/Desktop icons over the wallpaper; one worker for every monitor.
    DesktopFilesState {
        id: desktopFiles
        countdowns: tickTick.countdowns
        tasks: tickTick.today ? tickTick.tasks : null
        doneTasks: tickTick.doneToday
        recentTasks: tickTick.doneRead ? tickTick.done : null
        scheduledTasks: tickTick.today ? tickTick.scheduled : null
        today: tickTick.localDay
        minute: Math.floor(tickTick.now.getTime() / 60000) * 60000
        focus: focusState
        english: englishState
        addingTasks: tickTick.adding
        taskError: tickTick.error
        habits: tickTick.habits ? tickTick.habitsToday : null
        hasHabits: (tickTick.habits?.length ?? 0) > 0
        widgetMessages: {
            const connect = tickTick.needsToken ? Language.tr("Conecta TickTick desde el calendario de la barra", "Connect TickTick from the bar's calendar") : "";
            const unread = connect || (tickTick.today ? "" : tickTick.error);
            return {
                now: unread,
                week: unread,
                progress: connect || (tickTick.doneRead ? "" : tickTick.error),
                focus: focusState.saves && focusState.error || "",
                english: englishState.message,
                countdowns: tickTick.countdowns.length ? "" : connect || tickTick.countdownError
                    || (tickTick.countdownDay ? Language.tr("No tienes cuentas regresivas en TickTick", "You have no countdowns in TickTick") : ""),
                today: unread,
                habits: desktopFiles.hasHabits ? "" : connect || tickTick.habitError
                    || (tickTick.habits ? Language.tr("Aún no tienes hábitos: créalos en TickTick", "You have no habits yet: create them in TickTick") : "")
            };
        }
        onTaskCompleted: task => tickTick.mutate("complete", {id: task.id, projectId: task.projectId})
        onTaskAdded: title => tickTick.mutate("create", {title: title})
        onHabitChecked: habit => tickTick.mutate("checkin", Agenda.checkin(habit, tickTick.now))
        onCalendarRequested: tickTick.createRequested()
        onWidgetOptionsRequested: id => shell.openSettings(Widgets.PAGES.includes(id) ? "settings:personalization/" + id : "desktop-widget")
        onWidgetRefreshRequested: id => id === "countdowns" ? tickTick.refreshCountdowns() : id === "habits" ? tickTick.refreshHabits()
            : id === "focus" ? focusState.refresh() : tickTick.refresh()
        onWallpaperRequested: shell.toggleWallpaperPicker()
        onSettingsRequested: shell.openSettings("desktop-widget")
    }

    Variants {
        model: startup.ready ? Quickshell.screens : []
        SnapLayoutPanel {
            required property var modelData
            screen: modelData
            outputName: modelData.name
            state: snap
        }
    }
    Variants {
        model: startup.ready ? Quickshell.screens : []
        SnapAssistPanel {
            required property var modelData
            screen: modelData
            outputName: modelData.name
            state: snap
        }
    }
    Variants {
        model: startup.ready ? Quickshell.screens : []
        LevelOsd {
            required property var modelData
            screen: modelData
            outputName: modelData.name
            state: osdState
        }
    }
    // The strip of workspaces at the side of each monitor, and the room it takes where it is fixed.
    Variants {
        model: startup.ready && stageState.enabled ? Quickshell.screens.filter(s => stageState.modeOf(s) !== "off") : []
        Scope {
            id: staged
            required property var modelData
            StageWindow {
                screen: staged.modelData
                stage: stageState
            }
            LazyLoader {
                active: stageState.modeOf(staged.modelData) === "fixed"
                StageReservation {
                    screen: staged.modelData
                    rightSide: stageState.rightSide
                }
            }
        }
    }
    // A screenshot: every monitor frozen while it is made, its thumbnail, and the ones pinned on screen.
    Variants {
        model: screenshots.shot ? Quickshell.screens : []
        ScreenshotWindow {
            required property var modelData
            output: modelData
            capture: screenshots
        }
    }
    LazyLoader {
        active: !screenshots.active && (!!screenshots.result || !!screenshots.error)
        ScreenshotThumbnail {
            capture: screenshots
        }
    }
    Variants {
        model: screenshots.pins
        ScreenshotPin {
            required property var modelData
            picture: modelData
            capture: screenshots
        }
    }
    // What a recording shows of the keyboard and the mouse; no windows while it was not asked to.
    Variants {
        model: startup.ready && (inputShow.keys || inputShow.clicks) ? Quickshell.screens : []
        Scope {
            id: recorded
            required property var modelData
            ClicksShownPanel {
                output: recorded.modelData
                state: inputShow
            }
            KeysShownPanel {
                output: recorded.modelData
                state: inputShow
            }
        }
    }
    IpcHandler {
        target: "apps"
        function status(): string { return JSON.stringify(Object.assign({},shell.appSwitchStatus,{releasedSession:shell.releasedAppSession})); }
        function windows(token: string, direction: int): void { shell.cycleApps(token, direction, true); }
        function step(token: string, direction: int): void { shell.cycleApps(token, direction, false); }
        function release(token: string, restore: bool): void { shell.releasedAppSession=token; shell.releasedAppRestore=restore; shell.releaseApps(token,restore); }
        function cancel(): void { shell.cycleApps("cancel", 0, false); }
    }
    // Public IPC remains stable for Hyprland keybindings and external scripts.
    IpcHandler {
        function status(): string {
            return JSON.stringify(Object.assign({}, Theme.snapshot, {
                error: Theme.error,
                busy: Theme.busy
            }));
        }

        target: "theme"
    }
    IpcHandler {
        target: "volume"
        // The volume keys: the same steps as the wheel, but they may pass 100 %. False without
        // an output; Hyprland then uses wpctl.
        function step(direction: int): bool { return desktopState.stepVolume(direction, Infinity); }
        function mute(): bool {
            if (!desktopState.audioStatus)
                return false;
            desktopState.toggleMute();
            osdState.showVolume(true);
            return true;
        }
    }
    IpcHandler {
        target: "brightness"
        // Shows the level of the laptop's panel; utils/brightness has already changed it.
        // Not "show": qs ipc keeps that word for itself.
        function level(percent: int): void {
            brightnessState.heard(percent);
            osdState.showBrightness(percent);
        }
    }
    IpcHandler {
        target: "bluetooth"
        // The adapter, the paired devices and what is wrong with the sound of each audio device.
        function status(): string {
            return JSON.stringify({available: bluetoothState.available, powered: bluetoothState.powered, summary: bluetoothState.summary, problems: bluetoothState.problems, devices: bluetoothState.devices});
        }
        function refresh(): void { bluetoothState.refresh(); }
        function toggle(): void { shell.toggleBluetooth(); }
        // Reconnects an audio device and fixes its profile and default output.
        function repair(mac: string): void { bluetoothState.repair(mac); }
    }
    IpcHandler {
        target: "recording"
        // The applications recording audio now.
        function status(): string {
            return JSON.stringify(captureState.recorders);
        }
        // Their popup, on the focused monitor; nothing to open while nobody records.
        function toggle(): void { if (captureState.recording) shell.toggleRecording(); }
    }
    // Each answers true: the capture is the shell's, and who asked must not make another.
    IpcHandler {
        target: "screenshot"
        // For "copy", at once and only to the clipboard, or "edit" and "save", in the editor and also to the folder.
        function take(purpose: string): bool { screenshots.take(purpose); return true; }
        function screen(purpose: string): bool { screenshots.takeScreen(purpose); return true; }
        // The text in a region, in a language of Tesseract.
        function text(language: string): bool { screenshots.take("text", language); return true; }
        function cancel(): void { screenshots.cancel(); }
        function status(): string { return JSON.stringify({stage: screenshots.stage, result: screenshots.result, saves: screenshots.saves, error: screenshots.error, options: screenshots.options, pins: screenshots.pins.length}); }
    }
    IpcHandler {
        target: "screen-recorder"
        function status(): string {
            return JSON.stringify({phase: screenRecorder.phase, time: screenRecorder.time, summary: screenRecorder.summary, last: screenRecorder.last, options: screenRecorder.options});
        }
        // Its panel, on the focused monitor.
        function toggle(): void { shell.toggleScreenRecorder(); }
        // Records the focused monitor (or asks for the area) with the options left in the panel.
        function start(): void { screenRecorder.start(Hyprland.focusedMonitor?.name || ""); }
        function pause(): void { screenRecorder.pause(); }
        // SUPER + SHIFT + R: starts, or stops what is being recorded.
        function record(): void { screenRecorder.active ? stop() : start(); }
        function stop(): void { screenRecorder.stop(); }
    }
    IpcHandler {
        target: "language"
        function status(): string {
            return JSON.stringify({
                code: Language.code,
                busy: Language.busy,
                error: Language.error,
                snapshot: Language.snapshot
            });
        }
        function select(code: string): void {
            Language.select(code);
        }
    }
    IpcHandler {
        target: "controls"
        function geometry(): string {
            ControlCenter.geometryRequested();
            return JSON.stringify({
                regions: ControlCenter.regions,
                lastEnd: ControlCenter.lastDragEnd
            });
        }
        function modifier(side: string, pressed: bool): void {
            ControlCenter.modifier(side, pressed);
        }
        function finishEditing(): void {
            ControlCenter.finishEditing();
        }
        function edit(): void {
            shell.openSettings("controls");
        }
        function status(): string {
            return JSON.stringify({
                ready: ControlCenter.ready,
                error: ControlCenter.error,
                editing: ControlCenter.editing,
                barEditing: ControlCenter.barEditing,
                barTouches: Object.keys(ControlCenter.barTouches),
                controlHeld: ControlCenter.controlHeld,
                panel: ControlCenter.panelIds,
                bar: ControlCenter.barIds,
                drag: ControlCenter.drag
            });
        }
    }
    IpcHandler {
        function toggle(): void {
            shell.toggleSettings();
        }

        function open(page: string): void {
            // "settings:<section/page>" opens any page of the Settings window.
            if (["overview", "theme", "language", "controls", "desktop", "desktop-controls", "desktop-widget", "desktop-bar","wifi","audio","presentation"].includes(page) || /^settings(:[a-z0-9]+(\/[a-z0-9]+)?)?$/.test(page))
                shell.openSettings(page);
        }
        function close(): void { shell.closeSettings(); }
        function style(name: string): void { AppearanceSettings.setDesktopStyle(name); }
        target: "settings"
    }
    IpcHandler {
        function toggle(): void {
            shell.toggleLauncher();
        }
        function windows(): void {
            shell.toggleWindows();
        }
        function launchpad(): void {
            dockStore.launchpadRequested(Hyprland.focusedMonitor?.name || "");
        }

        function start():void {shell.toggleStartMenu();}
        target: "launcher"
    }
    IpcHandler {
        target: "power"
        function toggle(): void { shell.togglePower(); }
    }
    IpcHandler {
        target: "shortcuts"
        function toggle(): void {
            shell.toggleShortcuts();
        }
    }
    IpcHandler {
        target: "wallpaper"
        function toggle(): void {
            shell.toggleWallpaperPicker();
        }
    }
    // The normal workspace and monitor focus already update through Quickshell's
    // IPC model. Refresh snapshots for special overlays and workspace transfers.
    Timer {
        id: monitorRefresh
        interval: 0
        onTriggered: Hyprland.refreshMonitors()
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "activespecial" || event.name === "moveworkspacev2")
                monitorRefresh.start();
        }
    }
    Variants {
        model: startup.ready ? Quickshell.screens : []

        BarWindow {
            required property var modelData

            commands: shell
            desktop: desktopState
            dockState: dockStore
            globalMenus: globalMenuState
            hub: notifications
            scriptMenus: scriptMenus
            launcherState: launcherStore
            network: networkState
            screen: modelData
            light: brightnessState
            sunset: sunsetState
            ticktick: tickTick
            updates: updatesState
            vpn: vpnState
            bluetooth: bluetoothState
            capture: captureState
            recorder: screenRecorder
        }
    }
    Variants {
        // Wait for the saved preference so a disabled desktop never flashes in.
        model: startup.ready && desktopFiles.preferencesReady && desktopFiles.enabled ? Quickshell.screens : []

        DesktopWindow {
            required property var modelData

            screen: modelData
            store: desktopFiles
        }
    }
    Variants {
        model: startup.ready ? Quickshell.screens : []

        DockWindow {
            required property var modelData

            desktop: desktopState
            screen: modelData
            recentFiles: recentFiles.files
            stack: dockStack
            state: dockStore
            onSettingsRequested: shell.openSettings("settings:personalization/dock")
        }
    }
}
