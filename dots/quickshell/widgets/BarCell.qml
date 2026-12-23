pragma ComponentBehavior: Bound
import "../core"

// A status control of the bar: on glass in Skyline, the plain StatusTile in the other styles.
StatusTile {
    tiled: DesktopStyle.skyline
    bare: Appearance.barIslands
    iconSize: !tiled ? 16 : bare ? 15 : 13
    padding: !tiled ? 5 : bare ? 3 : 6
    textSize: tiled ? 11 : 12
}
