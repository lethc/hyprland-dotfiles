pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import "../../core"
import "../../widgets"
import "../../services/StageLogic.js" as Logic

// The strip of one monitor: the other workspaces it has open. Fixed, it has its own room; in the
// automatic mode it is out of sight until the pointer, or a window being dragged, touches the edge.
PanelWindow {
    id: strip

    required property var stage
    readonly property string mode: stage.modeOf(screen)
    readonly property bool fixed: mode === "fixed"
    readonly property bool rightSide: stage.rightSide
    readonly property var monitor: Hyprland.monitors.values.find(m => m.name === screen.name)
    readonly property string active: monitor?.activeWorkspace?.name || ""
    readonly property var names: Logic.stages(stage.entries, screen.name, active)
    readonly property string empty: Logic.nextEmpty(stage.entries.map(e => e.workspace).concat(Hyprland.monitors.values.map(m => m.activeWorkspace?.name || "")),
        stage.homeOf, screen.name, Quickshell.screens.map(s => s.name))

    // The window being dragged over this monitor, which the compositor reports: the pointer is its own.
    readonly property bool dragging: !!stage.snap.drag && stage.snap.monitorName === screen.name
    readonly property real dragDepth: rightSide ? screen.width - stage.snap.cursor.x : stage.snap.cursor.x
    readonly property bool dragInside: dragging && dragDepth < width
    readonly property int target: dragInside && shown ? Logic.hit(places, stage.snap.cursor.y) : -1

    property bool revealed: false
    readonly property bool shown: fixed || revealed
    readonly property bool wanted: hover.hovered || dragging && dragDepth < (revealed ? width : 4)
    onWantedChanged: {
        if (wanted) {
            conceal.stop();
            reveal.restart();
        } else {
            reveal.stop();
            conceal.restart();
        }
    }
    readonly property real top: DesktopStyle.bottom ? 0 : Appearance.barHeight
    readonly property real bottom: height - (DesktopStyle.bottom ? Appearance.barHeight : 0)
    readonly property var places: Logic.layout(names.length, top + 12, bottom - 12, 96, empty.length > 0)

    function nameAt(index) {
        return index < 0 ? "" : index < names.length ? names[index] : empty;
    }
    function choose(name) {
        stage.go(screen.name, name);
        revealed = false;
    }

    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickshell-stage"
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: Logic.WIDTH
    anchors {
        top: true
        bottom: true
        left: !strip.rightSide
        right: strip.rightSide
    }
    mask: Region {
        item: strip.shown ? area : edge
    }

    Timer {
        id: reveal
        interval: strip.dragging ? 60 : 130
        onTriggered: strip.revealed = true
    }
    Timer {
        id: conceal
        interval: 350
        onTriggered: strip.revealed = false
    }
    Connections {
        target: strip.stage.snap
        function onDropped(window, x, y) {
            if (window.monitor !== strip.screen.name || !strip.shown || (strip.rightSide ? strip.screen.width - x : x) >= strip.width)
                return;
            const name = strip.nameAt(Logic.hit(strip.places, y));
            if (name)
                strip.stage.send(window, name);
        }
    }

    Item {
        id: edge
        x: strip.rightSide ? strip.width - width : 0
        y: strip.top
        width: 2
        height: strip.bottom - strip.top
    }
    Item {
        id: area
        y: strip.top
        width: strip.width
        height: strip.bottom - strip.top
    }
    Item {
        anchors.fill: parent
        HoverHandler {
            id: hover
        }
        Item {
            id: body
            property real progress: strip.shown ? 1 : 0
            width: parent.width
            height: parent.height
            x: (strip.rightSide ? 1 : -1) * (1 - progress) * width
            visible: progress > 0
            Behavior on progress {
                NumberAnimation {
                    duration: strip.shown ? 210 : 150
                    easing.type: strip.shown ? Easing.OutCubic : Easing.InCubic
                }
            }
            GlassSurface {
                readonly property real first: strip.places.cards[0]?.y ?? strip.places.plus?.y ?? 0
                visible: !strip.fixed
                x: 6
                y: first - 14
                width: parent.width - 12
                height: parent.height - 2 * (first - 14) + (strip.top - (parent.height - strip.bottom))
            }
            Repeater {
                // No pictures are taken while the strip is out of sight.
                model: ScriptModel {
                    values: body.visible ? strip.names : []
                }
                StageCard {
                    id: card
                    required property string modelData
                    required property int index
                    readonly property var place: strip.places.cards[index]
                    stage: strip.stage
                    name: modelData
                    windows: strip.stage.entries.filter(e => e.workspace === modelData && !e.pinned).map(e => e.window)
                    rightSide: strip.rightSide
                    target: strip.target === index
                    quiet: strip.dragging
                    y: place?.y ?? 0
                    width: strip.width
                    height: place?.height ?? 0
                    onChosen: strip.choose(name)
                    Behavior on y {
                        NumberAnimation {
                            duration: 180
                            easing.type: Easing.OutCubic
                        }
                    }
                    NumberAnimation on opacity {
                        from: 0
                        to: 1
                        duration: 180
                    }
                }
            }
            Rectangle {
                id: plus
                readonly property bool target: strip.target >= 0 && strip.target === strip.names.length
                readonly property bool raised: target || plusMouse.containsMouse && !strip.dragging
                visible: !!strip.places.plus
                x: 24
                y: strip.places.plus?.y ?? 0
                width: parent.width - 48
                height: strip.places.plus?.height ?? 0
                radius: DesktopStyle.i3 ? 0 : 10
                color: raised ? Theme.alpha(Theme.accent, .3) : Theme.alpha(Theme.background, .35)
                border.width: 1
                border.color: raised ? Theme.accent : Appearance.hairline
                opacity: raised || strip.dragging || !strip.fixed ? 1 : .6
                Accessible.role: Accessible.Button
                Accessible.name: Language.tr("Ir a un espacio vacío", "Go to an empty workspace")
                Accessible.onPressAction: strip.choose(strip.empty)
                Text {
                    anchors.centerIn: parent
                    text: "add"
                    color: Theme.text
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 20
                }
                MouseArea {
                    id: plusMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: strip.choose(strip.empty)
                }
            }
        }
    }
}
