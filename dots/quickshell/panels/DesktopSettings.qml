pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Wayland
import QtQuick
import "../core"
import "../widgets"

PanelWindow {
    id: settings
    required property var barWindow
    signal colorsRequested()
    signal controlsRequested()
    screen: barWindow.screen
    visible: false
    color: "transparent"
    anchors {top:true;bottom:true;left:true;right:true}
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-desktop-settings"
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    Item {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: settings.visible=false
        MouseArea {anchors.fill:parent;onClicked:settings.visible=false}
        GlassSurface {
            width: Math.min(900,settings.width-48)
            height: Math.min(640,settings.height-72)
            radius: 16
            color: Theme.alpha(Theme.background,.97)
            anchors.centerIn: parent
            MouseArea {anchors.fill:parent}
            DesktopPersonalization {
                anchors.fill:parent
                onCloseRequested:settings.visible=false
                onColorsRequested:{settings.visible=false;settings.colorsRequested()}
                onControlsRequested:{settings.visible=false;settings.controlsRequested()}
            }
        }
    }
}
