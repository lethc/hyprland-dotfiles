pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../widgets"

BarTile {
    required property string workspaceName
    required property string activeWorkspace
    property string workspaceLabel: specialName
    readonly property string specialName: workspaceName.slice(8)
    readonly property bool selected: activeWorkspace === workspaceName

    Accessible.name: tooltipText
    tooltipText: workspaceLabel || Language.tr("Espacio especial", "Special workspace")
    emphasized: selected
    fill: selected ? Appearance.selection : "transparent"
    hoverFill: selected ? Appearance.pressed : Appearance.hover
    hoverInk: selected ? Theme.text : Theme.accent
    iconSize: 15
    ink: selected ? Theme.accent : Theme.muted
    interactive: true
    padding: 5
    scrollable: true

    onClicked: {
        // Lua decimal escapes preserve arbitrary names as string data.
        const name = specialName.replace(/["\\\x00-\x1f]/g, char => "\\" + ("00" + char.charCodeAt(0)).slice(-3));
        Language.execDetached(["hyprctl", "eval", 'hl.dispatch(hl.dsp.workspace.toggle_special("' + name + '"))']);
    }
}
