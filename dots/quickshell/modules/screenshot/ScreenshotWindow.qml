pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Wayland
import QtQuick
import "../../core"
import "Region.js" as Areas

// One monitor while a screenshot is made: its frozen picture, and over it the choice or the editor.
PanelWindow {
    id: window
    // Shared ScreenshotState.
    required property var capture
    // Its screen. The window's own `screen` changes as it is shown.
    required property var output
    readonly property string source: capture.shot?.outputs[output.name] ?? ""
    readonly property bool scrolling: capture.stage === "scrolling"
    // The capture takes the keys, except from the window that is being scrolled.
    readonly property bool focused: capture.output === output.name
    // From the choice to its file.
    readonly property bool editing: capture.choice?.output === output.name
    // Pixels of the picture in one of the desktop.
    readonly property real ratio: frozen.implicitWidth > 0 ? frozen.implicitWidth / output.width : 1
    readonly property var windows: Areas.localWindows(capture.shot?.windows, output)

    screen: output
    WlrLayershell.namespace: "quickshell-screenshot"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: focused && !scrolling ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    anchors { left: true; right: true; top: true; bottom: true }
    // Not before its picture is there: the change from the desktop to it must not be seen.
    visible: frozen.status === Image.Ready || (editing && capture.choice.kind === "image")

    // The wheel reaches what is scrolled through a hole.
    mask: scrolling ? holed : null
    Region {
        id: holed
        width: window.width
        height: window.height
        Region {
            intersection: Intersection.Subtract
            x: scroll.item?.box.x ?? 0
            y: scroll.item?.box.y ?? 0
            width: scroll.item?.box.width ?? 0
            height: scroll.item?.box.height ?? 0
        }
    }

    Image {
        id: frozen
        anchors.fill: parent
        opacity: window.scrolling ? 0 : 1
        source: window.source ? "file://" + window.source : ""
        cache: false
        smooth: Math.abs(window.ratio - window.devicePixelRatio) > .001
    }
    ChoosingLayer {
        anchors.fill: parent
        visible: window.capture.stage === "choosing"
        active: visible
        capture: window.capture
        output: window.output
        windows: window.windows
        ratio: window.ratio
        focus: visible
    }
    Loader {
        id: editor
        anchors.fill: parent
        active: window.editing
        focus: active
        sourceComponent: EditorLayer {
            capture: window.capture
            output: window.output
            frozen: window.source
            screenRatio: window.ratio
            scaling: window.devicePixelRatio
            focus: true
        }
    }
    Loader {
        id: scroll
        anchors.fill: parent
        active: window.scrolling
        sourceComponent: ScrollLayer {
            capture: window.capture
            output: window.output
        }
    }
    // While the picture is made the screen stays as it was left.
    Rectangle {
        anchors.fill: parent
        visible: !editor.active && !window.scrolling && window.capture.stage !== "choosing"
        color: "black"
        opacity: .45
    }
}
