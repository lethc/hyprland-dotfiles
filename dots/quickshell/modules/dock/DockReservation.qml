pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Wayland
import "../../core"

// Input-transparent layer: only fixed docks reserve a work-area strip. Keep it
// separate from DockWindow so its large animation surface never shifts inward
// in response to its own reservation or to another panel's exclusive zone.
PanelWindow {
    id: reservation

    required property var dockWindow

    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickshell-dock-reservation"
    color: "transparent"
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: dockWindow.reservedSpace
    implicitHeight: dockWindow.horizontal ? dockWindow.reservedSpace : 1
    implicitWidth: dockWindow.horizontal ? 1 : dockWindow.reservedSpace
    screen: dockWindow.screen
    visible: dockWindow.visible && dockWindow.reservedSpace > 0

    mask: Region {
    }

    anchors {
        bottom: true
        left: dockWindow.horizontal || DockConfig.position === "left"
        right: dockWindow.horizontal || DockConfig.position === "right"
        top: !dockWindow.horizontal
    }
}
