pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import "../core"
import "../widgets"

// A click-opened native popup can paint above the layer-shell taskbar. Its
// actions are shared with the legacy menu, including address/PID safeguards.
PopupWindow {
    id: popup
    required property var barWindow
    required property var actions
    property real positionX: 0
    property int currentIndex: -1
    function focusRow(index) {
        const item = rows.itemAt(index);
        if (item && item.visible && item.enabled) {
            currentIndex = index;
            item.forceActiveFocus();
        }
    }
    function advance(direction) {
        const start = currentIndex < 0 ? (direction > 0 ? -1 : 0) : currentIndex;
        for (let step = 1; step <= rows.count; ++step) {
            const index = (start + direction * step + rows.count) % rows.count;
            const item = rows.itemAt(index);
            if (item && item.visible && item.enabled) {
                focusRow(index);
                return;
            }
        }
    }
    onVisibleChanged: if (visible) {
        currentIndex = -1;
        Qt.callLater(() => { if (popup.visible) surface.forceActiveFocus(); });
    }
    anchor.window: barWindow
    anchor.rect.x: barWindow ? Math.max(6, Math.min(positionX - implicitWidth / 2, barWindow.width - implicitWidth - 6)) : 6
    anchor.rect.y: barWindow ? DesktopStyle.popupY(barWindow.height, implicitHeight, 6) : 0
    implicitWidth: 210
    implicitHeight: content.implicitHeight + 12
    color: "transparent"
    grabFocus: true
    visible: false
    MenuSurface {
        BarReveal { shown: popup.visible }
        id: surface
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: popup.visible = false
        Keys.onDownPressed: popup.advance(1)
        Keys.onUpPressed: popup.advance(-1)
        Column {
            id: content
            x: 6; y: 6; width: parent.width - 12
            Repeater {
                id: rows
                model: popup.actions
                DeepinMenuItem {
                    required property int index
                    required property var modelData
                    action: modelData
                    visible: modelData.available
                    width: content.width
                    height: visible ? implicitHeight : 0
                    hoverEnabled: true
                    highlighted: hovered || activeFocus
                    onHoveredChanged: if (hovered) popup.focusRow(index)
                    onTriggered: popup.visible = false
                }
            }
        }
    }
    Connections {
        target: DesktopStyle
        function onStyleNameChanged() { popup.visible = false; }
    }
}
