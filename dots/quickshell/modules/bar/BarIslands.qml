pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../core/BarIslands.js" as Plan

// The islands of glass behind one side of the bar. `surface` is its GridLayout, a sibling: its
// controls set where each island begins and ends.
Item {
    id: glass

    required property Item surface
    property var islands: []

    function slotFor(key) {
        return surface.children.find(child => child.reorderKey === key && child.visible) ?? null;
    }

    Repeater {
        model: glass.surface.visible ? glass.islands : []

        Rectangle {
            required property var modelData
            readonly property Item first: glass.slotFor(modelData.first)
            readonly property Item last: glass.slotFor(modelData.last)

            objectName: "bar-island-" + modelData.kind
            visible: !!first && !!last
            x: first ? glass.surface.x + first.x - Plan.pad : 0
            y: glass.surface.y - 1
            width: first && last ? last.x + last.width - first.x + 2 * Plan.pad : 0
            height: glass.surface.height + 2
            radius: height / 2
            color: Appearance.barGlass
            border.color: Appearance.barRim
            border.width: 1
        }
    }
}
