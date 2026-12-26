pragma ComponentBehavior: Bound
import QtQuick
import "../../../services/Countdowns.js" as Countdowns

// The chosen style, sized to its content. Used by the desktop and by the
// samples in Settings.
Item {
    id: view
    property string look: Countdowns.STYLES[0]
    property var items: []
    property int current: 0
    property real unit: 1
    property bool overWallpaper: true
    // The styles that show one countdown larger than the rest.
    readonly property bool turns: ["card", "rings", "number"].includes(look)
    implicitWidth: loader.width
    implicitHeight: loader.height
    Loader {
        id: loader
        sourceComponent: ({card: card, mosaic: mosaic, rings: rings, timeline: timeline, number: number})[view.look] || list
    }
    Component { id: list; CountdownList { items: view.items; current: view.current; unit: view.unit } }
    Component { id: card; CountdownCard { items: view.items; current: view.current; unit: view.unit } }
    Component { id: mosaic; CountdownMosaic { items: view.items; current: view.current; unit: view.unit } }
    Component { id: rings; CountdownRings { items: view.items; current: view.current; unit: view.unit } }
    Component { id: timeline; CountdownTimeline { items: view.items; current: view.current; unit: view.unit } }
    Component { id: number; CountdownNumber { items: view.items; current: view.current; unit: view.unit; overWallpaper: view.overWallpaper } }
}
