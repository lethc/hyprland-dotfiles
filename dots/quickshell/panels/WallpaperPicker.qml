pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import "../core"
import "../widgets"

// Picks the wallpaper from an arc of previews floating over the desktop, on the
// focused monitor. It has its own search and knows nothing about the universal
// search: scripts/wallpaper-picker.py lists the images and sets the one chosen.
PanelWindow {
    id: picker

    required property var barWindow
    property string current: ""
    property string error: ""
    property var items: []
    property bool loading: false

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    screen: barWindow.screen
    visible: false

    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-wallpapers"
    anchors {
        bottom: true
        left: true
        right: true
        top: true
    }

    onVisibleChanged: {
        if (!visible)
            return;
        error = "";
        // The folder is read again each time: the arc starts on what is there now.
        if (!probe.running) {
            loading = true;
            probe.running = true;
        }
        arc.open();
    }

    Process {
        id: probe

        command: ["python3", Paths.script("wallpaper-picker.py"), "list"]

        stdout: StdioCollector {
            onStreamFinished: {
                picker.loading = false;
                try {
                    const result = JSON.parse(text);
                    picker.current = result.current || "";
                    picker.items = result.items || [];
                } catch (e) {
                    picker.error = Language.tr("No se pudo leer la carpeta de fondos.", "Could not read the wallpaper folder.");
                }
            }
        }

        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0 || exitStatus !== 0) {
                picker.loading = false;
                if (!picker.error)
                    picker.error = Language.tr("No se pudo leer la carpeta de fondos.", "Could not read the wallpaper folder.");
            }
        }
    }
    MouseArea {
        anchors.fill: parent

        onClicked: picker.visible = false
    }
    // No window behind the arc: the cards and two small pills float over the desktop.
    WallpaperArc {
        id: arc

        anchors.centerIn: parent
        current: picker.current
        error: picker.error
        height: Math.min(fittingHeight, picker.screen.height - 40)
        items: picker.items
        loading: picker.loading
        width: Math.min(1600, picker.screen.width)

        onApplyRequested: (path, close) => {
            Language.execDetached(["python3", Paths.script("wallpaper-picker.py"), "apply", path]);
            picker.current = path;
            if (close)
                picker.visible = false;
        }
        onCloseRequested: picker.visible = false
    }
}
