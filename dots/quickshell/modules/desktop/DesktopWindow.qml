pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick

// The desktop for one monitor: a transparent bottom-layer surface over the
// wallpaper (awww draws on the background layer), below every window. Icons
// are shown on one monitor; every monitor keeps the desktop menu.
PanelWindow {
    id: desktop

    required property var store
    readonly property bool hasIcons: store.iconScreen === "" || store.iconScreen === screen.name
    property var menuRequest: null

    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "quickshell-desktop"
    // Hyprland's follow_mouse hands keyboard focus to any on-demand layer under
    // the pointer, so a full-screen desktop that always asked for it stole
    // focus from newly opened windows on the next pointer motion. Ask for the
    // keyboard only after the user clicks the desktop, and give it up as soon
    // as a window becomes active. A short exclusive pulse takes focus at once,
    // without waiting for pointer motion.
    property bool keyboardWanted: false
    property bool claimingKeyboard: false
    WlrLayershell.keyboardFocus: claimingKeyboard ? WlrKeyboardFocus.Exclusive
        : keyboardWanted ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    function claimKeyboard() {
        keyboardWanted = true;
        claimingKeyboard = true;
        claimTimer.restart();
    }
    function releaseKeyboard() {
        claimTimer.stop();
        claimingKeyboard = false;
        keyboardWanted = false;
    }
    Timer {
        id: claimTimer
        interval: 80
        onTriggered: desktop.claimingKeyboard = false
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            // A non-empty address means a window took focus (launch, click,
            // keybind or follow_mouse); an empty one is the desktop itself.
            if (event.name === "activewindowv2" && event.data)
                desktop.releaseKeyboard();
        }
    }
    // Normal exclusion keeps icons clear of the bar and a fixed dock.
    exclusionMode: ExclusionMode.Normal
    color: "transparent"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    function openMenu(request) {
        if (request.kind === "desktop")
            desktop.store.probeClipboard();
        menuRequest = request;
        menu.open(request.x, request.y);
    }

    DesktopSurface {
        id: surface
        anchors.fill: parent
        store: desktop.store
        showIcons: desktop.hasIcons
        focus: true
        onMenuRequested: (kind, x, y, cell) => desktop.openMenu({kind: kind, x: x, y: y, cell: cell})
        onCollectionMenuRequested: (category, x, y) => desktop.openMenu({kind: "collection", x: x, y: y, category: category})
        onInteracted: desktop.claimKeyboard()
    }

    DesktopMenus {
        id: builder
        store: desktop.store
        surface: surface
        onSettingsRequested: settings.show()
    }

    DesktopMenu {
        id: menu
        screen: desktop.screen
        // Rebuilt while open so late clipboard and template replies update it.
        rows: !desktop.menuRequest || !opened ? [] : desktop.menuRequest.kind === "desktop" ? builder.desktopRows(desktop.menuRequest.cell)
            : desktop.menuRequest.kind === "item" ? builder.itemRows() : builder.collectionRows(desktop.menuRequest.category)
        onOpenedChanged: if (!opened) {
            desktop.menuRequest = null;
            surface.forceActiveFocus();
            // Keyboard actions (F2 rename, Delete…) follow the menu; a menu
            // action that opened a window releases it again via activewindowv2.
            desktop.claimKeyboard();
        }
    }

    DesktopSettingsDialog {
        id: settings
        store: desktop.store
        screen: desktop.screen
    }

    Connections {
        target: desktop.store
        function onSettingsRequested(name) {
            if (name === desktop.screen.name)
                settings.show();
        }
    }
}
