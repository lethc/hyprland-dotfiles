pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import "../../core"
import "I3Logic.js" as I3

// A strip of i3-style tabs at the top of each screen: one tab per occupied
// workspace, titled with its last focused window. SUPER+1..9 already switch
// workspaces, so they work as "go to tab N"; a click does the same.
PanelWindow {
    id: strip

    required property var barWindow
    readonly property var colors: DesktopStyle.i3Colors
    // Rebuilt on Hyprland events, not as a binding: reading each workspace's
    // toplevel model while evaluating a binding re-triggered it (binding loop).
    property var tabs: []
    function update() {
        tabs = I3.tabs(Hyprland.workspaces.values, screen?.name ?? "");
    }
    Component.onCompleted: update()
    onScreenChanged: Qt.callLater(update)

    signal workspaceRequested(string name)

    screen: barWindow.screen
    visible: tabs.length > 0
    color: "transparent"
    implicitHeight: 20
    WlrLayershell.namespace: "quickshell-i3-tabs"
    WlrLayershell.layer: WlrLayer.Top
    anchors {
        left: true
        right: true
        top: true
    }

    // Titles and "last window" come from Hyprland's workspace snapshot.
    Timer {
        id: refresh
        interval: 60
        onTriggered: {
            Hyprland.refreshWorkspaces();
            Hyprland.refreshToplevels();
            strip.update();
            settle.restart();
        }
    }
    // Hyprland answers the refresh asynchronously; read the result once more.
    Timer {
        id: settle
        interval: 150
        onTriggered: strip.update()
    }
    Connections {
        target: Hyprland.workspaces
        function onValuesChanged() { Qt.callLater(strip.update); }
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (["activewindowv2", "windowtitlev2", "openwindow", "closewindow", "movewindowv2", "workspacev2", "focusedmonv2", "createworkspacev2", "destroyworkspacev2"].includes(event.name))
                refresh.restart();
        }
    }

    Rectangle {
        anchors.fill: parent
        color: strip.colors.background
    }
    Row {
        id: row
        anchors.fill: parent

        Repeater {
            model: strip.tabs

            Rectangle {
                id: tab
                required property var modelData
                required property int index
                readonly property var palette: strip.colors[I3.colorClass(modelData, strip.barWindow.isFocused)]
                width: Math.floor(row.width / strip.tabs.length) + (index === strip.tabs.length - 1 ? row.width % strip.tabs.length : 0)
                height: row.height
                color: palette.background
                border.width: 1
                border.color: palette.border

                Text {
                    anchors.fill: parent
                    anchors.leftMargin: 4
                    anchors.rightMargin: 4
                    verticalAlignment: Text.AlignVCenter
                    text: I3.title(tab.modelData)
                    elide: Text.ElideRight
                    color: tab.palette.text
                    font.family: DesktopStyle.monoFont
                    font.pixelSize: 11
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: strip.workspaceRequested(tab.modelData.name)
                }
            }
        }
    }
}
