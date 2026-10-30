pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import QtQuick.Controls
import "../../core"

// A first taskbar composition; shared dock actions preserve focus/media guards.
ListView {
    id: tasks
    required property var barWindow
    required property var desktop
    property real availableWidth: 0
    readonly property var state: barWindow.dockState
    readonly property bool hasApps: count>0
    implicitWidth: Math.max(0,Math.min(availableWidth,count*38))
    height: Appearance.barControlHeight
    orientation: ListView.Horizontal
    clip: true
    spacing: 4
    model: state.pinnedItems.concat(state.windows.filter(w => !state.pins.includes(state.windowAppId(w))).map(w => ({id:"window:"+w.address,window:w,name:w.title,icon:state.desktopEntry(w)?.icon || "application-x-executable"})))
    delegate: Rectangle {
        id: entry
        required property var modelData
        width: 34; height: tasks.height
        radius: Appearance.controlRadius
        color: pointer.containsMouse ? Appearance.hover : "transparent"
        Image {
            anchors.centerIn: parent
            width: 24; height: 24
            source: tasks.desktop.appIcon(entry.modelData.icon || entry.modelData.id)
            fillMode: Image.PreserveAspectFit
        }
        MouseArea {
            id: pointer;anchors.fill:parent;hoverEnabled:true;cursorShape:Qt.PointingHandCursor
            onClicked: {
                if (entry.modelData.window) tasks.state.activate(entry.modelData.window,null);
                else tasks.state.activateApp(entry.modelData.id,false,null);
            }
        }
        ToolTip {visible:pointer.containsMouse;text:entry.modelData.name || entry.modelData.id;delay:700}
    }
}
