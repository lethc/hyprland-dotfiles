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
    readonly property var area: Logic.area(monitor?.lastIpcObject, AppearanceSettings.snapFlush, state.monitorName === outputName ? state.insets : [0, 0])
    readonly property var zone: state.selection ? state.layouts[state.selection.layout]?.zones[state.selection.zone] : null
    readonly property var preview: zone ? Logic.zoneBox(zone, area.width, area.height, AppearanceSettings.snapFlush ? 0 : 12) : null
    property var lastPreview: null
    onPreviewChanged: if (preview) lastPreview = preview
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
    // It stays until it has faded out: the window lands in its zone under the preview.
    readonly property bool open: state.shown && state.monitorName === outputName
    visible: open || chooser.opacity > 0 || zonePreview.opacity > 0

    Rectangle {
        id: zonePreview
        // The first zone appears in place; only going from one to another slides.
        readonly property bool slides: opacity > 0.05
        visible: opacity > 0
        opacity: panel.preview ? 1 : 0
        x: panel.area.x + (panel.lastPreview?.x || 0)
        y: panel.area.y + (panel.lastPreview?.y || 0)
        width: Math.max(1, panel.lastPreview?.width || panel.area.width)
        height: Math.max(1, panel.lastPreview?.height || panel.area.height)
        scale: panel.preview || !panel.open ? 1 : 0.96
        radius: DesktopStyle.i3 ? 0 : 10
        color: Theme.alpha(Theme.accent, 0.17)
        border.width: 2
        border.color: Theme.alpha(Theme.accent, 0.85)
        Behavior on x { enabled: zonePreview.slides; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on y { enabled: zonePreview.slides; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on width { enabled: zonePreview.slides; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on height { enabled: zonePreview.slides; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: panel.open ? 120 : 200; easing.type: Easing.OutCubic } }
    }
    GlassSurface {
        id: chooser
        x: panel.picker.x
        y: panel.picker.y + (panel.open ? 0 : -12)
        opacity: panel.open ? 1 : 0
        scale: panel.open ? 1 : 0.97
        transformOrigin: Item.Top
        Behavior on y { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 120 } }
        Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        width: panel.picker.width
        height: panel.picker.height
        radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 6 : 20)
        Text {
            x: 16
            y: 9
            width: parent.width - 32
            elide: Text.ElideRight
            text: Language.tr("Suelta arriba para usar Completa · O elige una zona", "Release at the top to fill the screen · Or choose a zone")
            color: Theme.text
            font.family: Appearance.uiFont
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
                        radius: DesktopStyle.i3 ? 0 : 6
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
                                radius: DesktopStyle.i3 ? 0 : 3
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
                        font.family: Appearance.uiFont
                        font.pixelSize: 10
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }
}
