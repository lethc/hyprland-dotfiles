pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import "../core"
import "../widgets"
import "AppSwitchLogic.js" as Logic

PanelWindow {
    id: root
    required property var dockState
    required property var resolveIcon
    property var apps: []
    property bool windowsOnly: false
    property int selected: 0
    property int windowIndex: -1
    property bool restoreRequested: false
    property string session: ""
    signal stateReported(var state)
    function report() { stateReported({visible:visible, windowsOnly:windowsOnly, session:session, selected:selected, windowIndex:windowIndex, restore:restoreRequested,
        apps:apps.map(a=>({id:a.id,name:a.name,windows:a.windows.map(w=>({address:w.address,pid:w.pid,minimized:w.minimized}))}))}); }
    onVisibleChanged: report()
    onSelectedChanged: report()
    onWindowIndexChanged: report()
    onRestoreRequestedChanged: report()
    readonly property var chosen: apps[selected] || null
    function cycle(token, direction, windowMode) {
        if (visible && windowsOnly !== !!windowMode) visible=false;
        if (!visible) {
            const active = dockState.windowAddress(Hyprland.activeToplevel);
            const records = dockState.windows.filter(w => !w.workspace.name.startsWith("special:") || dockState.isMinimized(w)).map(w => {
                const entry = dockState.desktopEntry(w);
                const address = dockState.windowAddress(w);
                const pid = Number(w.lastIpcObject?.pid);
                const history = dockState.windowFocusOrder.findIndex(r => r.address === address && r.pid === pid);
                return {id:entry?.id || w.wayland?.appId || w.lastIpcObject?.class || address,
                    name:entry?.name || w.lastIpcObject?.class || "Aplicación", icon:entry?.icon || w.lastIpcObject?.class || "application-x-executable",
                    address:address, pid:pid, title:w.title || "", minimized:dockState.isMinimized(w),
                    rank:address === active ? -1 : history >= 0 ? history : 1000 + Number(w.lastIpcObject?.focusHistoryID || 0)};
            }).filter(w => w.address && w.pid > 0);
            windowsOnly = !!windowMode;
            apps = Logic.entries(records, active, windowsOnly);
            if (!apps.length) return;
            session = token;
            selected = 0;
            restoreRequested = false;
            visible = true;
            dialog.forceActiveFocus();
        }
        selected = Logic.step(selected, direction, apps.length);
        windowIndex = -1;
        icons.positionViewAtIndex(selected, ListView.Contain);
    }
    function finish(forceRestore) {
        if (!visible) return;
        const record = Logic.target(chosen, forceRestore || restoreRequested, windowIndex);
        visible = false;
        if (!record) return;
        // Resolve the snapshot against the live model; the dock worker also
        // rechecks the address/PID in Hyprland before any activation or restore.
        const window = dockState.windows.find(w => dockState.windowAddress(w) === record.address && Number(w.lastIpcObject?.pid) === record.pid);
        if (window) dockState.activate(window);
    }
    function chooseWindow(direction) {
        if (!chosen) return;
        windowIndex = Logic.step(windowIndex < 0 ? (direction > 0 ? -1 : 0) : windowIndex, direction, chosen.windows.length);
        restoreRequested = chosen.windows[windowIndex].minimized;
    }
    visible: false
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-app-switcher"
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    anchors { top:true; bottom:true; left:true; right:true }
    MouseArea { anchors.fill:parent; onClicked:root.visible=false }
    GlassSurface {
        id: dialog
        anchors.centerIn:parent
        // i3 has no switcher popup: Alt+Tab still cycles, but unseen. Opacity
        // (not visible) keeps the keyboard focus that ends the session.
        opacity: DesktopStyle.i3 ? 0 : 1
        width: Math.min(root.screen.width-48, Math.max(350, Math.min(root.apps.length,10)*88+40))
        height: 174 + (root.windowIndex >= 0 ? windowList.height+12 : 0)
        radius:DesktopStyle.i3 ? 0 : 24
        focus:true
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) root.visible=false;
            else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) root.cycle(root.session, event.key === Qt.Key_Backtab || (event.modifiers & Qt.ShiftModifier) ? -1 : 1, root.windowsOnly);
            else if (event.key === Qt.Key_Left || event.key === Qt.Key_Right) root.cycle(root.session,event.key === Qt.Key_Left ? -1 : 1, root.windowsOnly);
            else if ([Qt.Key_Down, Qt.Key_Up, Qt.Key_J, Qt.Key_K].includes(event.key)) {
                const direction = event.key === Qt.Key_Down || event.key === Qt.Key_J ? 1 : -1;
                if (root.windowsOnly) root.cycle(root.session,direction,true);
                else root.chooseWindow(direction);
            }
            else if (event.key === Qt.Key_Meta || event.key === Qt.Key_Super_L || event.key === Qt.Key_Super_R) root.restoreRequested=true;
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) root.finish(root.restoreRequested);
            else return;
            event.accepted=true;
        }
        Keys.onReleased: event => {
            if (event.key === Qt.Key_Alt || event.key === Qt.Key_AltGr) {
                root.finish(!!(event.modifiers & Qt.MetaModifier)); event.accepted=true;
            }
        }
        ListView {
            id: icons
            x:20; y:18; width:parent.width-40; height:90
            orientation:ListView.Horizontal; clip:true; model:root.apps
            delegate: Rectangle {
                id: tile
                required property var modelData
                required property int index
                width:88; height:88; radius:DesktopStyle.i3 ? 0 : 16
                color:root.selected===index ? Theme.alpha(Theme.accent,.24) : "transparent"
                border.width:root.selected===index ? 1 : 0
                border.color:Theme.alpha(Theme.accent,.5)
                AppIcon { anchors.centerIn:parent; anchors.verticalCenterOffset:root.windowsOnly ? -8 : 0
                    width:root.windowsOnly ? 52 : 62; height:width; iconSource:root.resolveIcon(tile.modelData.icon) }
                Text { x:4;y:66;width:80;height:18;visible:root.windowsOnly;text:tile.modelData.name
                    color:Theme.text;font.family:Appearance.uiFont;font.pixelSize:10;elide:Text.ElideRight;horizontalAlignment:Text.AlignHCenter }
                Rectangle { x:65;y:65;width:16;height:16;radius:DesktopStyle.i3 ? 0 : 8;color:Theme.surface;visible:tile.modelData.windows.every(w=>w.minimized)
                    Text { anchors.centerIn:parent;text:"−";color:Theme.muted;font.pixelSize:14 }
                }
                MouseArea { anchors.fill:parent; onClicked:{root.selected=tile.index;root.finish(true);} }
            }
        }
        Text {
            x:16;y:112;width:parent.width-32;height:24;horizontalAlignment:Text.AlignHCenter
            text:root.chosen?.name || "";color:Theme.text;font.family:Appearance.uiFont;font.pixelSize:16;font.bold:true;elide:Text.ElideRight
        }
        Text {
            x:12;y:143;width:parent.width-24;horizontalAlignment:Text.AlignHCenter
            text:root.restoreRequested ? "Restaurar al soltar Alt" : (root.windowsOnly ? "j/k: ventanas de esta app · Super: restaurar · Esc: cancelar" : "Super: restaurar · j/k o ↑/↓: ventanas · Esc: cancelar")
            color:root.restoreRequested ? Theme.accent : Theme.muted;font.family:Appearance.uiFont;font.pixelSize:11
        }
        ListView {
            id: windowList
            x:20;y:174;width:parent.width-40;visible:root.windowIndex>=0
            height:Math.min(5,root.chosen?.windows.length || 0)*28
            clip:true
            currentIndex: root.windowIndex
            onCurrentIndexChanged: if (currentIndex>=0) positionViewAtIndex(currentIndex,ListView.Contain)
            model:root.windowIndex>=0 ? root.chosen?.windows || [] : []
            delegate: Rectangle {
                    required property var modelData
                    required property int index
                    width:windowList.width;height:28;radius:DesktopStyle.i3 ? 0 : 6;color:index===root.windowIndex ? Theme.alpha(Theme.accent,.24) : "transparent"
                    Text { anchors.fill:parent;anchors.margins:5;text:(parent.modelData.minimized ? "−  " : "")+parent.modelData.title;color:Theme.text;font.family:Appearance.uiFont;font.pixelSize:12;elide:Text.ElideRight }
                    MouseArea { anchors.fill:parent;onClicked:{root.windowIndex=parent.index;root.finish(true);} }
            }
        }
    }
}
