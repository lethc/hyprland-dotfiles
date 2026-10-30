pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import "../core"
import "../widgets"

FloatingWindow {
    id: settings
    required property var barWindow
    signal colorsRequested()
    signal controlsRequested()
    // Stable identity for the narrowly scoped floating/decoration rules.
    title: "Quickshell Settings"
    screen: barWindow.screen
    visible: false
    color: "transparent"
    minimumSize: Qt.size(640,420)
    implicitWidth: Math.min(900,barWindow.screen.width-48)
    implicitHeight: Math.min(640,barWindow.screen.height-96)
    onClosed: visible=false
    GlassSurface {
        anchors.fill:parent
        radius:16
        color:Theme.alpha(Theme.background,.97)
        focus:true
        Keys.onEscapePressed:settings.visible=false
        DesktopPersonalization {
            anchors.fill:parent
            onMoveRequested:settings.startSystemMove()
            onCloseRequested:settings.visible=false
            onColorsRequested:{settings.visible=false;settings.colorsRequested()}
            onControlsRequested:{settings.visible=false;settings.controlsRequested()}
        }
        WindowResizeHandles {anchors.fill:parent;window:settings;z:100}
    }
}
