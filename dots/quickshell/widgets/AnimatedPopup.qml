pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Hyprland
import QtQuick

// A click-opened bar popup that can animate its exit. It keeps the API of
// PopupWindow (`visible`, `anchor`, sizes, children) so callers stay the
// same, but `visible` is the logical state: the native window stays mapped
// for BarReveal's exit animation after it turns false.
//
// An xdg_popup grab cannot animate: the compositor dismisses the popup on an
// outside click and Quickshell destroys it at once. Instead a Hyprland focus
// grab on the popup alone reports outside clicks (desktop, windows, the bar
// icon that opened it) and the popup closes itself, animated. Keyboard focus
// still goes to the popup, the grab's only surface.
Scope {
    id: popup

    property bool visible: false
    // Not `data`: that would shadow Scope.data and put this file's own
    // children (the window itself) inside the window.
    default property alias content: win.data
    property alias anchor: win.anchor
    property alias color: win.color
    property alias implicitWidth: win.implicitWidth
    property alias implicitHeight: win.implicitHeight
    property alias mask: win.mask
    readonly property alias width: win.width
    readonly property alias height: win.height
    readonly property alias contentItem: win.contentItem
    readonly property alias window: win
    // Mapped, including while the exit animation runs.
    readonly property bool mapped: win.visible
    property int exitDuration: 180
    property real dismissedAt: 0

    // An outside click closed the popup moments ago.
    function justDismissed(within = 350) {
        return Date.now() - dismissedAt < within;
    }
    // Opens even then, for a control that changes what the popup shows.
    function reopen() {
        dismissedAt = 0;
        visible = true;
    }

    onVisibleChanged: {
        if (visible) {
            // A click on the icon that opened the popup first clears the grab
            // (closing it) and then reaches the icon, whose toggle would open
            // it again. Treat that pair as a single close.
            if (justDismissed()) {
                visible = false;
                return;
            }
            hold.stop();
            // Wait for the backing surface; an earlier grab whitelists nothing.
            Qt.callLater(() => {
                if (popup.visible && win.visible)
                    grab.active = true;
            });
        } else {
            grab.active = false;
            hold.restart();
        }
    }

    PopupWindow {
        id: win
        grabFocus: false
        color: "transparent"
        visible: popup.visible || hold.running
        HoverHandler {
            id: pointer
        }
    }
    Timer {
        id: hold
        interval: popup.exitDuration
    }
    HyprlandFocusGrab {
        id: grab
        windows: [win]
        onCleared: {
            // The dock's transparent overlay surface lies over the bottom of
            // the screen: a click there reaches this popup but counts as
            // outside. With the pointer on the popup, it is not.
            if (pointer.hovered && popup.visible) {
                Qt.callLater(() => grab.active = popup.visible);
                return;
            }
            popup.dismissedAt = Date.now();
            popup.visible = false;
        }
    }
}
