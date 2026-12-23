pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import "../core"
import "../widgets"
import "../core/BarDefaultsReport.js" as BarReport
import "settings/SettingsCatalog.js" as Catalog

FloatingWindow {
    id: settings
    required property var barWindow
    required property var controlProvider
    property var desktopFiles: null
    // Web search engine names, for the top bar defaults page.
    property var searchEngines: []
    // UniversalSearchState, for the search page.
    property var universal: null
    // Applies a BarDefaultsReport row edit through the setter that owns it.
    // "reset" rows ignore value and restore the default.
    function applyBarEdit(edit, value) {
        if (!edit)
            return;
        const key = edit.key;
        switch (edit.target) {
        case "appearance":
            if (key === "barMaterial") AppearanceSettings.setBarMaterial(value);
            else if (key === "barTheme") AppearanceSettings.setBarTheme(value);
            else if (key === "archLogoMode") AppearanceSettings.setArchLogoMode(value);
            else if (key === "workspaceNameMode") AppearanceSettings.setWorkspaceNameMode(value);
            else if (["workspaceNameShown", "workspaceNameBold", "workspaceNameItalic", "workspaceNameOutline"].includes(key)) AppearanceSettings.setWorkspaceNameStyle(key, value);
            else if (key === "systemStatsMode") AppearanceSettings.setSystemStatsMode(value);
            else if (key === "updatesCountMode") AppearanceSettings.setUpdatesCountMode(value);
            else if (key === "webSearchEngine") AppearanceSettings.setWebSearchEngine(value);
            break;
        case "clock":
            AppearanceSettings.setClockOption(key, value);
            break;
        case "control":
            ControlCenter.setLocation(key, value);
            break;
        case "order":
            BarLayout.update({[key]: []});
            break;
        case "orders":
            BarLayout.resetOrder();
            (edit.outputs || []).forEach(output => BarLayout.resetMonitor(output));
            break;
        case "monitorBars":
            (edit.outputs || []).forEach(output => ControlCenter.resetMonitorBar(output));
            break;
        case "monitorOrders":
            (edit.outputs || []).forEach(output => BarLayout.resetMonitor(output));
            break;
        }
    }
    // "section" or "section/page" (see panels/settings/SettingsCatalog.js).
    property string page: "personalization"
    function open(path) {
        page = Catalog.normalize(path);
        visible = true;
    }
    property var monitorList: []
    readonly property bool previewActive: visible && page === "personalization/controls"
    readonly property var detectedMonitors: previewActive ? Hyprland.monitors.values.map(m => ({
                name: m.name,
                width: m.lastIpcObject?.width,
                height: m.lastIpcObject?.height
            })) : []
    onPreviewActiveChanged: BarLayout.requestPreviews(barWindow.screen.name, previewActive)
    function syncMonitors() {
        // IPC refreshes may replace monitor objects without changing a display.
        // Keep delegates alive while they hold a pointer grab.
        if (JSON.stringify(monitorList) !== JSON.stringify(detectedMonitors))
            monitorList = detectedMonitors;
    }
    onDetectedMonitorsChanged: syncMonitors()
    Component.onCompleted: syncMonitors()
    onVisibleChanged: {
        if (visible) {
            HyprSettings.refresh();
            return;
        }
        if (controlPage?.visible)
            controlPage.leave();
        rememberSize();
    }
    // Stable identity for the narrowly scoped floating/decoration rules.
    title: "Quickshell Settings"
    screen: barWindow.screen
    visible: false
    color: "transparent"
    minimumSize: Qt.size(680, page === "personalization/controls" ? 560 : 460)
    // The window reopens at the size it was closed with.
    readonly property real cornerRadius: Math.max(0, Number(HyprSettings.value("decoration.rounding")) || 0)
    property var savedSize: null
    function readSize(text) {
        try {
            const data = JSON.parse(text);
            if (Number.isFinite(data.width) && Number.isFinite(data.height))
                savedSize = {width: data.width, height: data.height};
        } catch (e) {}
    }
    implicitWidth: Math.max(680, Math.min(savedSize ? savedSize.width : 940, barWindow.screen.width - 48))
    implicitHeight: Math.max(460, Math.min(savedSize ? savedSize.height : 680, barWindow.screen.height - 96))
    function rememberSize() {
        const w = Math.round(width), h = Math.round(height);
        if (w < 200 || h < 200 || (savedSize && savedSize.width === w && savedSize.height === h))
            return;
        savedSize = {width: w, height: h};
        sizeFile.setText(JSON.stringify(savedSize) + "\n");
    }
    FileView {
        id: sizeFile
        path: Quickshell.shellPath("state/settings-window.json")
        blockLoading: true
        atomicWrites: true
        printErrors: false
        // Every monitor's bar has its own Settings window; they share one size.
        watchChanges: true
        onFileChanged: reload()
        onLoaded: settings.readSize(text())
    }
    onClosed: visible = false
    GlassSurface {
        anchors.fill: parent
        // Hyprland rounds and borders this window with decoration.rounding;
        // any other radius leaves a gap between its border and these corners.
        radius: DesktopStyle.i3 ? 0 : settings.cornerRadius
        color: Theme.alpha(Theme.background, .97)
        focus: true
        Keys.onEscapePressed: {
            if (BarLayout.unlocked) {
                ControlCenter.finishEditing();
                controlPage.cancelDrag();
            } else if (!personalization.back()) {
                if (settings.page === "personalization/controls")
                    settings.page = "personalization";
                else
                    settings.visible = false;
            }
        }
        DesktopPersonalization {
            id: personalization
            anchors.fill: parent
            path: settings.page
            radius: DesktopStyle.i3 ? 0 : settings.cornerRadius
            // Built only while the page is open; the snapshots stay live.
            barReport: barActive ? BarReport.report({appearance: AppearanceSettings.snapshot, controls: ControlCenter.snapshot, layout: BarLayout.snapshot, skyline: DesktopStyle.skyline, blocked: BarBackdropState.noneBlocked ? {barMaterial: ["none"]} : {}}, Language.english, settings.searchEngines) : []
            desktopFiles: settings.desktopFiles
            sunset: settings.barWindow.sunset ?? null
            universal: settings.universal
            searchEngines: settings.searchEngines
            onNavigateRequested: path => settings.page = path
            onBarEditRequested: (edit, value) => settings.applyBarEdit(edit, value)
            onMoveRequested: settings.startSystemMove()
            onCloseRequested: settings.visible = false
        }
        ControlSettingsPage {
            id: controlPage
            parent: personalization.contentItem
            anchors.fill: parent
            visible: personalization.controlsActive
            provider: settings.controlProvider
            monitors: settings.monitorList
            onBackRequested: settings.page = "personalization"
        }
        WindowResizeHandles {
            anchors.fill: parent
            window: settings
            z: 100
        }
    }

    BusyCursor { busy: Theme.busy || Language.busy || DesktopProfiles.busy || HyprSettings.pendingMonitor || HyprSettings.hyprbarBusy || !!settings.barWindow?.sunset?.busy }
}
