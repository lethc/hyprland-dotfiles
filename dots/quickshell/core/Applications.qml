pragma Singleton
pragma ComponentBehavior: Bound
import Quickshell
import QtQuick

// Visible desktop applications, published once per DesktopEntries rescan.
//
// Quickshell 0.3.2 watches every parent of the application folders, $HOME
// included, so any file briefly created there (a shell's history lock when a
// terminal starts, for example) triggers a full rescan. The rescan removes
// and re-adds entries one by one, and each step used to re-run the launcher
// and control-centre catalogues: about 2 seconds with the GUI thread blocked,
// which delayed Hyprland events such as the active workspace. Wait until
// the model settles and copy it once instead.
Scope {
    id: applications

    // DesktopEntry objects, for launching and live lookups.
    property var values: []
    // Plain copies of the fields catalogues show. Reading entry properties in
    // a binding would re-run it whenever the rescan refreshes each entry.
    property var entries: []

    function sync() {
        const visible = DesktopEntries.applications.values.filter(app => !app.noDisplay);
        entries = visible.map(app => ({id: app.id, name: app.name, icon: app.icon}));
        values = visible;
    }

    Component.onCompleted: sync()

    Connections {
        target: DesktopEntries.applications
        function onValuesChanged() {
            settle.restart();
        }
    }
    Timer {
        id: settle
        interval: 100
        onTriggered: applications.sync()
    }
}
