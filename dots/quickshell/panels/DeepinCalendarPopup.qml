pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import "../core"
import "../widgets"

PopupWindow {
    id: popup
    required property var barWindow
    signal fullViewRequested
    anchor.window: barWindow
    anchor.rect.x: Math.max(8, barWindow.width - implicitWidth - 12)
    anchor.rect.y: DesktopStyle.popupY(barWindow.height, implicitHeight, 10)
    implicitWidth: Math.min(580, barWindow.screen.width - 24)
    implicitHeight: 310
    color: "transparent"
    grabFocus: true
    visible: false
    GlassSurface {
        BarReveal { shown: popup.visible }
        anchors.fill: parent
        radius: DesktopStyle.kali ? 6 : 12
        focus: true
        Keys.onEscapePressed: popup.visible = false
        DeepinCalendar {
            anchors.fill: parent
            onFullViewRequested: {
                popup.visible = false;
                popup.fullViewRequested();
            }
        }
    }
}
