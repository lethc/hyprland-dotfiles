pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Wayland
import "../../services/StageLogic.js" as Logic

// The room of a fixed strip. On a layer of its own, above the bar's: Hyprland gives the edges from the
// lowest layer up, so the bar keeps the whole width.
PanelWindow {
    id: space

    required property bool rightSide

    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-stage-space"
    color: "transparent"
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: Logic.WIDTH
    implicitWidth: 1
    mask: Region {}
    anchors {
        top: true
        bottom: true
        left: !space.rightSide
        right: space.rightSide
    }
}
