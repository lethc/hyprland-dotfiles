pragma ComponentBehavior: Bound
import "../core"

// A status control of the bar: a tile in Skyline, the plain StatusTile in the other styles.
StatusTile {
    tiled: DesktopStyle.skyline
    iconSize: tiled ? 15 : 16
    textSize: tiled ? 11 : 12
}
