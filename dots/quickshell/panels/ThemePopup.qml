pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import "../core"
import "../widgets"

AnimatedPopup {
    id: popup
    required property var barWindow
    property real positionX: 0
    signal settingsRequested
    anchor.rect.x: Math.max(8, Math.min(positionX, barWindow.width - implicitWidth - 12))
    anchor.rect.y: DesktopStyle.popupY(barWindow.height, implicitHeight, 6)
    anchor.window: barWindow
    color: "transparent"
    implicitHeight: Math.min(content.implicitHeight + 40, Math.max(160, barWindow.screen.height - barWindow.height - 24))
    implicitWidth: 340
    visible: false
    GlassSurface {
        BarReveal { shown: popup.visible }
        anchors.fill: parent
        border.color: Appearance.hairline
        color: Appearance.panel
        radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 6 : 20)
        ThemeContent {
            id: content
            anchors.fill: parent
            anchors.margins: 20
            onSettingsRequested: popup.settingsRequested()
        }
        BusyCursor { busy: Theme.busy }
    }
}
