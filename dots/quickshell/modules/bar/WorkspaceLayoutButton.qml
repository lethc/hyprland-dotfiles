pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../widgets"

// The layout of the current workspace, at the end of its segment. Its menu opens on hover too.
BarTile {
    id: tile
    required property var layoutState
    signal menuRequested(var item)
    signal hoverChanged(bool inside)
    icon: layoutState.selected.icon
    iconSize: 13
    implicitWidth: 24
    ink: Theme.text
    fill: "transparent"
    outline: "transparent"
    interactive: true
    scrollable: true
    Accessible.name: "Elegir layout del workspace: " + layoutState.selected.name
    onClicked: menuRequested(tile)
    onHoveredChanged: {
        hoverChanged(hovered);
        if (hovered && !BarLayout.unlocked)
            delay.restart();
        else
            delay.stop();
    }
    // A segment that goes away under the pointer would leave the menu waiting for it.
    Component.onDestruction: if (hovered)
        hoverChanged(false)
    Timer {
        id: delay
        interval: 220
        onTriggered: if (tile.hovered && !BarLayout.unlocked)
            tile.menuRequested(tile)
    }
}
