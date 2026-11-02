pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../widgets"

BarTile {
    id: tile
    required property var layoutState
    signal windowsRequested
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
    secondaryClick: true
    tooltipText: Language.tr("Ventanas y espacios · Super + Tab\nClic derecho: elegir layout", "Windows and workspaces · Super + Tab\nRight-click: choose layout")
    Accessible.name: Language.tr("Ventanas y espacios", "Windows and workspaces")
    onClicked: windowsRequested()
    onRightClicked: {
        layoutState.refresh();
        menuRequested(tile);
    }
    onHoveredChanged: hoverChanged(hovered)
}
