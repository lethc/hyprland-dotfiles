pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import "../../core"
import "../../widgets"
import "../../services/StageLogic.js" as Logic
import "../../panels/WorkspaceOverview.js" as Overview

// A workspace of the strip: its windows, tilted towards the middle of the screen, and their icons.
Item {
    id: card

    required property var stage
    required property string name
    // The windows of the workspace, the last used first.
    required property var windows
    property bool target: false
    property bool rightSide: false
    // A window is being dragged: only its target stands out.
    property bool quiet: false
    readonly property bool raised: target || mouse.containsMouse && !quiet
    readonly property var drawn: windows.slice(0, 3)
    readonly property var frames: Logic.previews(drawn.map(Overview.windowRect), picture.width, picture.height)
    // One icon for each application.
    readonly property var icons: windows.map(w => stage.icon(w)).filter((source, index, all) => all.indexOf(source) === index)
    signal chosen

    Accessible.role: Accessible.Button
    Accessible.name: Language.tr("Ir al espacio ", "Go to workspace ") + stage.label(name)
    Accessible.onPressAction: chosen()

    Item {
        id: picture
        x: 14
        y: 2
        width: card.width - 28
        height: Math.max(1, card.height - 18)
        scale: card.raised ? 1.05 : 1
        Behavior on scale {
            NumberAnimation {
                duration: 160
                easing.type: Easing.OutCubic
            }
        }
        property real angle: (card.rightSide ? -1 : 1) * (card.raised ? 8 : 26)
        Behavior on angle {
            NumberAnimation {
                duration: 160
                easing.type: Easing.OutCubic
            }
        }
        transform: Matrix4x4 {
            matrix: Qt.matrix4x4(...Logic.tilt(picture.angle, picture.width / 2, picture.height / 2))
        }
        Repeater {
            // Only what changes: rebuilding every capture while a window closes ends the shell.
            model: ScriptModel {
                values: card.drawn
            }
            Item {
                id: tile
                required property var modelData
                required property int index
                readonly property var frame: card.frames[index]
                x: frame?.x ?? 0
                y: frame?.y ?? 0
                width: frame?.width ?? 0
                height: frame?.height ?? 0
                z: -index
                ClippingRectangle {
                    anchors.fill: parent
                    radius: DesktopStyle.i3 ? 0 : 6
                    color: Theme.surfaceAlt
                    ScreencopyView {
                        id: view
                        anchors.fill: parent
                        captureSource: tile.modelData?.wayland ?? null
                        live: false
                        paintCursor: false
                        visible: hasContent
                        // A window is ten times larger than this: without steps in between it only shimmers.
                        layer.enabled: true
                        layer.smooth: true
                        layer.mipmap: true
                        layer.textureSize: Qt.size(Math.ceil(width * 4), Math.ceil(height * 4))
                        Connections {
                            target: card.stage
                            function onRevisionChanged() {
                                // The first picture comes by itself.
                                if (view.hasContent)
                                    view.captureFrame();
                            }
                        }
                    }
                }
                Rectangle {
                    anchors.fill: parent
                    radius: DesktopStyle.i3 ? 0 : 6
                    color: "transparent"
                    antialiasing: true
                    border.width: card.target ? 2 : 1
                    border.color: card.raised ? Theme.accent : Appearance.hairline
                }
            }
        }
    }
    Row {
        id: badges
        x: card.rightSide ? card.width - width - 14 : 14
        y: card.height - height
        spacing: -5
        Repeater {
            model: card.icons.slice(0, 3)
            AppIcon {
                required property string modelData
                required property int index
                z: -index
                width: 26
                height: 26
                iconSource: modelData
            }
        }
    }
    Rectangle {
        x: card.rightSide ? 14 : card.width - width - 14
        y: card.height - height - 2
        width: Math.min(card.width - badges.width - 34, title.implicitWidth + 12)
        height: 17
        radius: DesktopStyle.i3 ? 0 : height / 2
        color: card.raised ? Theme.accent : Theme.alpha(Theme.background, .82)
        Text {
            id: title
            anchors.centerIn: parent
            width: Math.min(implicitWidth, parent.width - 10)
            text: card.stage.label(card.name)
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: card.raised ? Theme.colors.onAccent : Theme.text
            font.family: Appearance.uiFont
            font.pixelSize: 11
            font.bold: true
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: card.chosen()
    }
}
