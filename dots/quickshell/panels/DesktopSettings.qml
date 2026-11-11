pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Hyprland
import QtQuick
import "../core"
import "../widgets"
import "../core/BarDefaultsReport.js" as BarReport

FloatingWindow {
    id: settings
    required property var barWindow
    required property var controlProvider
    property var desktopFiles: null
    // Web search engine names, for the top bar defaults page.
    property var searchEngines: []
    // Applies a BarDefaultsReport row edit through the setter that owns it.
    // "reset" rows ignore value and restore the default.
    function applyBarEdit(edit, value) {
        if (!edit)
            return;
        const key = edit.key;
        switch (edit.target) {
        case "appearance":
            if (key === "barMaterial") AppearanceSettings.setBarMaterial(value);
            else if (key === "archLogoMode") AppearanceSettings.setArchLogoMode(value);
            else if (key === "workspaceNameMode") AppearanceSettings.setWorkspaceNameMode(value);
            else if (["workspaceNameBold", "workspaceNameItalic", "workspaceNameOutline"].includes(key)) AppearanceSettings.setWorkspaceNameStyle(key, value);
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
        case "monitorBars":
            (edit.outputs || []).forEach(output => ControlCenter.resetMonitorBar(output));
            break;
        case "monitorOrders":
            (edit.outputs || []).forEach(output => BarLayout.resetMonitor(output));
            break;
        }
    }
    property string page: "personalization"
    property var monitorList: []
    readonly property bool previewActive: visible && page === "controls"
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
    onVisibleChanged: if (!visible && controlPage)
        controlPage.cancelDrag()
    signal colorsRequested
    signal controlsRequested
    // Stable identity for the narrowly scoped floating/decoration rules.
    title: "Quickshell Settings"
    screen: barWindow.screen
    visible: false
    color: "transparent"
    minimumSize: Qt.size(640, page === "controls" ? 560 : 420)
    implicitWidth: Math.min(900, barWindow.screen.width - 48)
    implicitHeight: Math.min(640, barWindow.screen.height - 96)
    onClosed: visible = false
    GlassSurface {
        anchors.fill: parent
        radius: DesktopStyle.kali ? 6 : DesktopStyle.deepin ? 12 : 16
        color: Theme.alpha(Theme.background, .97)
        focus: true
        Keys.onEscapePressed: {
            if(BarLayout.unlocked){ControlCenter.finishEditing();controlPage.cancelDrag();}
            else if (["controls", "desktop", "bar"].includes(settings.page))
                settings.page = "personalization";
            else
                settings.visible = false;
        }
        DesktopPersonalization {
            id: personalization
            anchors.fill: parent
            controlsActive: settings.page === "controls"
            desktopActive: settings.page === "desktop"
            barActive: settings.page === "bar"
            // Built only while the page is open; the snapshots stay live.
            barReport: barActive ? BarReport.report({appearance: AppearanceSettings.snapshot, controls: ControlCenter.snapshot, layout: BarLayout.snapshot}, Language.english, settings.searchEngines) : []
            desktopFiles: settings.desktopFiles
            onPersonalizationRequested: settings.page = "personalization"
            onDesktopRequested: settings.page = "desktop"
            onBarRequested: settings.page = "bar"
            onBarEditRequested: (edit, value) => settings.applyBarEdit(edit, value)
            onMoveRequested: settings.startSystemMove()
            onCloseRequested: settings.visible = false
            onColorsRequested: {
                settings.visible = false;
                settings.colorsRequested();
            }
            onControlsRequested: settings.page = "controls"
        }
        ControlSettingsPage {
            id: controlPage
            parent: personalization.contentItem
            anchors.fill: parent
            visible: settings.page === "controls"
            provider: settings.controlProvider
            monitors: settings.monitorList
            onMoveRequested: settings.startSystemMove()
            onCloseRequested: settings.visible = false
            onBackRequested: settings.page = "personalization"
        }
        WindowResizeHandles {
            anchors.fill: parent
            window: settings
            z: 100
        }
    }
}
