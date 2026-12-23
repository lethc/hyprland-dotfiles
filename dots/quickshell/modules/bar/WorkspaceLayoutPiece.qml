pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../widgets"

// Skyline: the layout of the current workspace after the workspaces, icon and name like the
// controls on the right. A click, with either button, opens its menu.
BarCell {
    id: piece

    required property var group
    readonly property var layout: group.layoutState.selected
    // After a click the hint would come up over the menu.
    property bool quiet: false

    function toggle() {
        quiet = true;
        group.layoutMenuToggled(piece);
    }

    Accessible.name: Language.tr("Elegir layout del workspace: ", "Choose the workspace layout: ") + layout.name
    icon: layout.icon
    label: layout.shortName
    // Whole pixels, or what comes after it goes blurry.
    implicitWidth: Math.ceil(labelContentWidth)
    interactive: true
    scrollable: true
    secondaryClick: true
    tooltipText: quiet ? "" : "Layout: " + layout.name

    onHoveredChanged: if (!hovered)
        quiet = false
    onClicked: toggle()
    onRightClicked: toggle()
    onScrolled: direction => group.scrollWorkspace(direction)
}
