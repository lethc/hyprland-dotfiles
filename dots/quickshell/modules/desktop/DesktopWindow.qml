pragma ComponentBehavior: Bound
import Quickshell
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
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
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
