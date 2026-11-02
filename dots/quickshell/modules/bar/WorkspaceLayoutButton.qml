pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../widgets"

BarTile {
    id: tile
    required property var layoutState
    signal menuRequested(var item)
    signal hoverChanged(bool inside)
    icon: layoutState.selected.icon
    iconSize: 15
    label: layoutState.selected.shortName
    implicitHeight: Appearance.barControlHeight
    ink: Theme.text
    fill: "transparent"
    outline: "transparent"
    padding: 5
    interactive: true
    Accessible.name: "Elegir layout del workspace: " + layoutState.selected.name
    onClicked: menuRequested(tile)
    onHoveredChanged: {
        hoverChanged(hovered);
        if (hovered && !BarLayout.unlocked) {
            layoutState.refresh();
            delay.restart();
        }
        else
            delay.stop();
    }
    Timer {
        id: delay
        interval: 220
        onTriggered: if (tile.hovered && !BarLayout.unlocked)
            tile.menuRequested(tile)
    }
}
