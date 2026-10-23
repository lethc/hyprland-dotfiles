pragma ComponentBehavior: Bound
import "../core"

// Compact transparent control used inside status capsules.
BarTile {
    fill: "transparent"
    hoverFill: Appearance.hover
    hoverInk: Theme.text
    iconSize: 16
    implicitHeight: Appearance.barControlHeight
    ink: Theme.text
    outline: "transparent"
    padding: 5
    radius: 4
    textSize: 12
}
