pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import "../../core"

// The desktop for one monitor: a transparent bottom-layer surface over the
// wallpaper (awww draws on the background layer), below every window. Icons
// are shown on one monitor; every monitor keeps the desktop menu.
PanelWindow {
    id: desktop

    required property var store
    readonly property string output: screen?.name ?? ""
    // Nothing is known about the monitors for a moment at startup.
    readonly property bool hasIcons: store.monitorNames.length === 0 || store.iconScreens.includes(output)
    readonly property bool hasCountdowns: store.countdownScreens.includes(output)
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
        claimCheck.restart();
    }
    function releaseKeyboard() {
        claimTimer.stop();
        claimCheck.stop();
        claimingKeyboard = false;
        keyboardWanted = false;
    }
    // Taking the keyboard leaves the previous window active in Hyprland, and
    // a click only refocuses a window that is not already active. Clicking
    // that window afterwards therefore left the keyboard on the desktop, with
    // no event to release it. Give the keyboard back whenever the pointer
    // leaves the desktop; Hyprland then refocuses the last window. Leaving
    // ends a rename like clicking elsewhere does: the editor saves on focus loss.
    function pointerLeft() {
        if (!keyboardWanted)
            return;
        if (surface.renamingName)
            surface.forceActiveFocus();
        releaseKeyboard();
    }
    Timer {
        id: claimTimer
        interval: 80
        onTriggered: desktop.claimingKeyboard = false
    }
    Timer {
        // A claim made while the pointer is elsewhere (a menu closed over a
        // window) gets no leave event; let it go unless a rename needs it.
        id: claimCheck
        interval: 250
        onTriggered: if (!pointer.hovered && !surface.renamingName)
            desktop.releaseKeyboard()
    }
    // While a layer with keyboard interactivity holds the keyboard, Hyprland
    // maps new windows without initial focus, and releasing the layer then
    // refocuses the previous window. So once the user has clicked the desktop,
    // apps launched from the dock, search or a keybind opened unfocused, and no
    // activewindowv2 ever arrived to release the keyboard. Hand the new window
    // the focus Hyprland withheld. Pinned windows (picture-in-picture, sticky
    // notes) are skipped, because their rules ask for no initial focus.
    function focusOpenedWindow(address) {
        if (!/^[0-9a-fA-F]+$/.test(address))
            return;
        const selector = '"address:0x' + address + '"';
        Language.execDetached(["hyprctl", "eval",
            "local w = hl.get_window(" + selector + ") "
            + "if w ~= nil and w.mapped and not w.hidden and not w.pinned then "
            + "hl.dispatch(hl.dsp.focus({ window = " + selector + " })) end"]);
    }
    Connections {
        target: Hyprland
        enabled: desktop.keyboardWanted
        function onRawEvent(event) {
            // A non-empty address means a window took focus (launch, click,
            // keybind or follow_mouse); an empty one is the desktop itself.
            if (event.name === "activewindowv2" && event.data) {
                desktop.releaseKeyboard();
            } else if (event.name === "openwindow") {
                desktop.releaseKeyboard();
                desktop.focusOpenedWindow(event.data.split(",")[0]);
            }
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
        onCountdownRestChanged: WidgetSpace.report(desktop.output, countdownRest, width)
        onWidthChanged: WidgetSpace.report(desktop.output, countdownRest, width)
        Component.onDestruction: WidgetSpace.report(desktop.output, null, 0)
        store: desktop.store
        output: desktop.output
        showIcons: desktop.hasIcons
        showCountdowns: desktop.hasCountdowns
        focus: true
        onMenuRequested: (kind, x, y, cell) => desktop.openMenu({kind: kind, x: x, y: y, cell: cell})
        onCollectionMenuRequested: (category, x, y) => desktop.openMenu({kind: "collection", x: x, y: y, category: category})
        onCountdownMenuRequested: (x, y) => desktop.openMenu({kind: "countdowns", x: x, y: y})
        onInteracted: desktop.claimKeyboard()

        HoverHandler {
            id: pointer
            onHoveredChanged: if (!hovered)
                desktop.pointerLeft()
        }
    }

    DesktopMenus {
        id: builder
        store: desktop.store
        surface: surface
    }

    DesktopMenu {
        id: menu
        screen: desktop.screen
        // Rebuilt while open so late clipboard and template replies update it.
        rows: !desktop.menuRequest || !opened ? [] : desktop.menuRequest.kind === "desktop" ? builder.desktopRows(desktop.menuRequest.cell)
            : desktop.menuRequest.kind === "item" ? builder.itemRows() : desktop.menuRequest.kind === "countdowns" ? builder.countdownRows() : builder.collectionRows(desktop.menuRequest.category)
        onOpenedChanged: if (!opened) {
            desktop.menuRequest = null;
            surface.forceActiveFocus();
            // Keyboard actions (F2 rename, Delete…) follow the menu; a menu
            // action that opened a window releases it again via activewindowv2.
            desktop.claimKeyboard();
        }
    }
}
