pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../core/WorkspaceMap.js" as Plan
import "../../widgets"

// A workspace of the Skyline bar: the plan of its windows, the focused one in the accent and,
// in the "mix" theme, each with the icon of its application. A click goes to the window under
// the pointer. The current workspace stands out, and holding the pointer over it opens the menu
// of its layout. The special ones have an icon.
BarTile {
    id: map

    required property var group
    required property string workspace
    readonly property bool selected: group.barWindow.taskWorkspaceName === workspace
    readonly property bool special: group.isSpecial(workspace)
    // As text, so the pieces only change when one of them does.
    readonly property string plan: special ? "[]" : JSON.stringify(Plan.pieces(group.windowsOn(workspace), group.area, canvas.width, canvas.height))
    readonly property var pieces: JSON.parse(plan)

    Accessible.name: selected && !special ? Language.tr("Ventanas y espacios", "Windows and workspaces") : group.describe(workspace)
    readonly property bool icons: Appearance.barLook === "mix"
    // Glass around the plan: more where its ends are round.
    readonly property int margin: Appearance.barIslands ? 3 : 4

    active: selected
    bare: Appearance.barIslands
    cornerRadius: Appearance.barIslands ? 5 : 9
    fill: Appearance.barIslands && selected ? Theme.alpha(Theme.text, .16) : "transparent"
    tiled: true
    implicitWidth: special ? (Appearance.barIslands ? 20 : 18) : canvas.width + 2 * margin + (numeral.visible ? Math.ceil(numeral.implicitWidth) + 5 : 0)
    icon: special ? group.specialIcons[workspace] || "layers" : ""
    iconSize: Appearance.barIslands ? 14 : 13
    interactive: true
    scrollable: true
    secondaryClick: !special
    // The current one opens the menu of its layout in the same place.
    tooltipText: selected ? "" : group.describe(workspace)

    function pieceAt(x, y) {
        return Plan.pieceAt(pieces, x - canvas.x, y - canvas.y);
    }

    onClicked: {
        layoutDelay.stop();
        const piece = pieceAt(pointerX, pointerY);
        if (special)
            group.toggleSpecial(workspace);
        else if (!selected)
            group.activateWorkspace(workspace, piece?.address);
        else if (piece && !piece.active)
            group.focusWindow(piece.address);
        else
            group.windowsRequested();
    }
    onRightClicked: {
        layoutDelay.stop();
        group.workspaceNameMenuRequested(map);
    }
    onScrolled: direction => group.scrollWorkspace(direction)
    // Each change once, and only its own: leaving a neighbour comes after entering this one.
    property bool layoutHovered: false
    function reportHover(inside) {
        if (inside === layoutHovered)
            return;
        layoutHovered = inside;
        group.layoutHoverChanged(inside);
    }
    onSelectedChanged: if (!selected)
        reportHover(false)
    onHoveredChanged: {
        reportHover(hovered && selected);
        if (hovered && selected && !BarLayout.unlocked)
            layoutDelay.restart();
        else
            layoutDelay.stop();
    }
    // One that goes away under the pointer would leave the menu waiting for it.
    Component.onDestruction: reportHover(false)

    Timer {
        id: layoutDelay
        interval: 350
        onTriggered: if (map.hovered && map.selected && !BarLayout.unlocked)
            map.group.layoutMenuRequested(map)
    }
    Text {
        id: numeral

        x: map.margin + 3
        height: parent.height
        verticalAlignment: Text.AlignVCenter
        renderType: Text.CurveRendering
        visible: !map.special && AppearanceSettings.workspaceNameShown
        color: map.selected && AppearanceSettings.workspaceNameMode === "accent" ? Theme.accent : Theme.text
        font.family: Appearance.uiFont
        font.pixelSize: 11
        font.bold: map.selected && AppearanceSettings.workspaceNameBold
        font.italic: map.selected && AppearanceSettings.workspaceNameItalic
        style: map.selected && AppearanceSettings.workspaceNameOutline ? Text.Outline : Text.Normal
        styleColor: Theme.contrast(color, Theme.background) >= Theme.contrast(color, Theme.text) ? Theme.background : Theme.text
        text: map.group.labelFor(map.workspace)
        textFormat: Text.PlainText
    }
    Item {
        id: canvas

        visible: !map.special
        x: map.width - width - map.margin
        y: 4
        width: map.icons ? 40 : Appearance.barIslands ? 28 : 30
        height: map.height - 8

        Repeater {
            // A count, so that a piece moves to its new place instead of being made again.
            model: map.pieces.length

            Item {
                id: piece

                required property int index
                readonly property var place: map.pieces[index] ?? null

                x: place?.x ?? 0
                y: place?.y ?? 0
                z: place?.z ?? 0
                width: place?.width ?? 0
                height: place?.height ?? 0

                Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                Behavior on height { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                // Its edge over another window, in the colour of the tile.
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -1
                    radius: 4
                    visible: piece.place?.over ?? false
                    color: Theme.background
                }
                Rectangle {
                    anchors.fill: parent
                    radius: Math.min(3, height / 2)
                    // Opaque: a see-through one would show the window under it.
                    color: map.selected && piece.place?.active ? Theme.accent : Qt.tint(Theme.background, Theme.alpha(Theme.text, map.selected ? .60 : .45))
                }
                AppIcon {
                    // A little taller than a low window rather than too small to tell.
                    readonly property int size: (piece.place?.height ?? 0) < 6 ? 0 : Math.min(10, (piece.place?.width ?? 0) - 1)

                    anchors.centerIn: parent
                    visible: map.icons && size >= 7
                    width: size
                    height: size
                    sourceSize: Qt.size(28, 28)
                    iconSource: visible ? map.group.desktop.windowIcon(piece.place?.app ?? "") : ""
                }
            }
        }
    }
}
