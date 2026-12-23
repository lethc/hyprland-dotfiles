pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Wayland
import QtQuick
import "../core"
import "../widgets"
import "../services/LauncherGeometry.js" as Geometry

// A standalone catalog, or an input-transparent ghost for manual bar editing.
PanelWindow {
    id: panel
    required property var barWindow
    required property var provider
    property bool opened: false
    readonly property var origin: barWindow.monitor?.lastIpcObject || ({x: 0, y: 0})
    readonly property var area: Geometry.bounds(width, height, barWindow.height, {
        enabled: !DesktopStyle.bottom && DockConfig.enabled && (DockConfig.monitor === "all" || DockConfig.monitor === "focused" || DockConfig.monitor === screen.name),
        position: DockConfig.position,
        iconSize: DockConfig.iconSize,
        magnification: DockConfig.magnification,
        padding: DockConfig.padding,
        margin: DockConfig.margin
    }, DesktopStyle.bottom)
    readonly property bool dragging: !!ControlCenter.drag?.barOnly && ControlCenter.drag.output === barWindow.screen.name
    function point(item, x, y) {
        const p = item.mapToItem(panel.contentItem, x, y);
        return Qt.point(origin.x + p.x, origin.y + p.y);
    }
    onOpenedChanged: {
        if (opened) {
            closeHold.stop();
            return;
        }
        ControlCenter.touchBar("gallery:" + barWindow.screen.name, false);
        closeHold.restart();
        if (ControlCenter.drag?.source === "bar-gallery" && dragging)
            ControlCenter.cancelDrag("bar gallery closed");
    }
    Connections {
        target: ControlCenter
        function onEditingFinished() { panel.opened = false; }
    }
    screen: barWindow.screen
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-bar-controls"
    // Do not change keyboard interactivity in response to drag start/end.
    WlrLayershell.keyboardFocus: opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    // Stay mapped while BarReveal plays the exit; the mask already drops input.
    visible: opened || dragging || closeHold.running
    Timer {
        id: closeHold
        interval: 180
    }
    mask: Region {
        y: DesktopStyle.bottom ? 0 : panel.barWindow.height
        width: panel.opened ? panel.width : 0
        height: panel.opened ? panel.height - panel.barWindow.height : 0
    }
    Item {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: ControlCenter.finishEditing()
        MouseArea {
            anchors.fill: parent
            enabled: panel.opened
            onClicked: ControlCenter.finishEditing()
        }
        ControlGallery {
            BarReveal { shown: panel.opened }
            outputName: panel.barWindow.screen.name
            id: gallery
            provider: panel.provider
            barOnly: true
            visible: panel.opened
            width: Math.min(750, panel.area.width)
            height: Math.min(720, panel.area.height)
            x: panel.area.x + panel.area.width - width
            y: panel.area.y
            onCloseRequested: ControlCenter.finishEditing()
            onQueryChanged: ControlCenter.barActivity()
            onCategoryChanged: ControlCenter.barActivity()
            HoverHandler {
                enabled: panel.opened
                onHoveredChanged: ControlCenter.touchBar("gallery:" + panel.barWindow.screen.name, hovered)
            }
            onSelected: id => {
                if (BarLayout.unlocked)
                    ControlCenter.moveBarControl(panel.barWindow.screen.name,id);
            }
            onDragBegin: (id, item, x, y) => {
                const p = panel.point(item, x, y);
                ControlCenter.beginDrag(id, "bar-gallery", panel.screen.name, p.x, p.y);
            }
            onDragMove: (item, x, y) => {
                const p = panel.point(item, x, y);
                ControlCenter.updateDrag(p.x, p.y);
            }
            onDragEnd: (item, x, y) => {
                const p = panel.point(item, x, y);
                ControlCenter.finishDrag(p.x, p.y);
            }
        }
        ControlTile {
            visible: panel.dragging
            enabled: false
            ghost: true
            z: 1000
            width: 82
            height: 82
            shape: "circle"
            controlId: ControlCenter.drag?.id || ""
            info: panel.provider.dataFor(controlId)
            x: (ControlCenter.drag?.x || 0) - panel.origin.x - width / 2
            y: (ControlCenter.drag?.y || 0) - panel.origin.y - height / 2
        }
    }
}
