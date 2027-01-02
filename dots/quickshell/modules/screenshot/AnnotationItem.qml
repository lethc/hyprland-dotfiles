pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import "Annotations.js" as Draw

// One annotation, drawn the same on screen and in the file.
Item {
    id: item
    required property var shape
    // What a mosaic covers: the picture alone, without what is drawn over it.
    required property Item picture
    // Pixels of the file in one of the desktop.
    property real ratio: 1
    // The text being written is drawn by its editor.
    property bool writing: false
    readonly property string tool: shape.tool
    readonly property var room: Draw.paintBox(shape)
    readonly property var box: Draw.bounds(shape)
    readonly property var drawn: Draw.paths(shape)
    readonly property color colour: shape.colour

    Loader {
        active: !!(item.drawn.line || item.drawn.fill)
        sourceComponent: Item {
            // A box of its own: as a layer, the strokes of a highlighter do not add up where they cross.
            readonly property real margin: item.tool === "highlighter" ? Draw.markWidth(item.shape) : 0
            x: item.room.x - margin
            y: item.room.y - margin
            width: item.room.width + 2 * margin
            height: item.room.height + 2 * margin
            opacity: item.tool === "highlighter" ? .42 : 1
            layer.enabled: item.tool === "highlighter"
            layer.textureSize: Qt.size(Math.ceil(width * item.ratio), Math.ceil(height * item.ratio))
            Shape {
                x: -parent.x
                y: -parent.y
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: item.drawn.line ? item.colour : "transparent"
                    strokeWidth: item.tool === "highlighter" ? Draw.markWidth(item.shape) : item.shape.width
                    fillColor: "transparent"
                    capStyle: ["arrow", "double", "polyline", "curve"].includes(item.tool) ? ShapePath.FlatCap : ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    PathSvg { path: item.drawn.line || "" }
                }
                ShapePath {
                    strokeColor: "transparent"
                    strokeWidth: -1
                    fillColor: item.drawn.fill ? item.colour : "transparent"
                    PathSvg { path: item.drawn.fill || "" }
                }
            }
        }
    }
    Loader {
        active: item.tool === "mosaic" && item.box.width >= 1 && item.box.height >= 1
        sourceComponent: ShaderEffectSource {
            readonly property real block: 6 + item.shape.width * 1.5
            x: item.box.x
            y: item.box.y
            width: item.box.width
            height: item.box.height
            sourceItem: item.picture
            sourceRect: Qt.rect(x, y, width, height)
            // One pixel for each block: the picture is reduced to it, and shown without smoothing.
            textureSize: Qt.size(Math.max(1, Math.round(width / block)), Math.max(1, Math.round(height / block)))
            smooth: false
        }
    }
    Loader {
        active: item.tool === "badge"
        sourceComponent: Rectangle {
            readonly property real reach: Draw.badgeRadius(item.shape)
            x: item.shape.points[0].x - reach
            y: item.shape.points[0].y - reach
            width: 2 * reach
            height: 2 * reach
            radius: reach
            color: item.colour
            Text {
                anchors.centerIn: parent
                text: item.shape.number
                color: .299 * item.colour.r + .587 * item.colour.g + .114 * item.colour.b > .62 ? "black" : "white"
                font.family: "Google Sans Flex"
                font.bold: true
                font.pixelSize: Math.round(parent.reach * (text.length > 2 ? .8 : 1.15))
                renderType: Text.CurveRendering
            }
        }
    }
    Loader {
        active: item.tool === "text" && !item.writing
        sourceComponent: Text {
            x: item.box.x
            y: item.box.y
            width: item.box.width
            text: item.shape.text
            textFormat: Text.PlainText
            color: item.colour
            wrapMode: Text.Wrap
            font.family: item.shape.font
            font.pixelSize: item.shape.size
            renderType: Text.CurveRendering
        }
    }
}
