pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import "../core"
import "../widgets"
import "SnapLogic.js" as Logic

PanelWindow {
    id: panel
    required property var state
    required property string outputName
    readonly property var monitor: Hyprland.monitorFor(screen)
    readonly property var picker: Logic.picker(width, state.layouts.length || 1)
    readonly property var area: Logic.area(monitor?.lastIpcObject)
    readonly property var zone: state.selection ? state.layouts[state.selection.layout]?.zones[state.selection.zone] : null
    readonly property var preview: zone ? Logic.zoneBox(zone, area.width, area.height, 12) : null
    WlrLayershell.namespace: "quickshell-snap"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    anchors {
        left: true
        right: true
        top: true
        bottom: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}
    visible: state.shown && state.monitorName === outputName

    Rectangle {
        visible: panel.preview !== null
        x: panel.area.x + (panel.preview?.x || 0)
        y: panel.area.y + (panel.preview?.y || 0)
        width: Math.max(1, panel.preview?.width || 1)
        height: Math.max(1, panel.preview?.height || 1)
        radius: 10
        color: Theme.alpha(Theme.accent, 0.17)
        border.width: 2
        border.color: Theme.alpha(Theme.accent, 0.85)
    }
    GlassSurface {
        x: panel.picker.x
        y: panel.picker.y
        width: panel.picker.width
        height: panel.picker.height
        radius: 12
        Text {
            x: 16
            y: 9
            text: Language.t("Distribuir ventana · Suelta sobre una zona")
            color: Theme.text
            font.family: "Google Sans Flex"
            font.pixelSize: 12
        }
        Row {
            x: 16
            y: 30
            spacing: 10
            Repeater {
                model: panel.state.layouts
                Item {
                    id: layout
                    required property var modelData
                    required property int index
                    width: panel.picker.cardWidth
                    height: 84
                    Rectangle {
                        width: parent.width
                        height: 58
                        color: Appearance.control
                        border.color: Appearance.hairline
                        radius: 6
                        Repeater {
                            model: layout.modelData.zones
                            Rectangle {
                                required property var modelData
                                required property int index
                                readonly property var box: Logic.zoneBox(modelData, layout.width - 8, 50, 3)
                                readonly property bool chosen: panel.state.selection?.layout === layout.index && panel.state.selection?.zone === index
                                x: 4 + box.x
                                y: 4 + box.y
                                width: box.width
                                height: box.height
                                radius: 3
                                color: chosen ? Theme.accent : Theme.alpha(Theme.text, 0.17)
                                border.width: 1
                                border.color: chosen ? Theme.accent : Theme.alpha(Theme.text, 0.25)
                            }
                        }
                    }
                    Text {
                        y: 65
                        width: parent.width
                        text: layout.modelData.name
                        color: Theme.muted
                        horizontalAlignment: Text.AlignHCenter
                        font.family: "Google Sans Flex"
                        font.pixelSize: 10
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }
}
