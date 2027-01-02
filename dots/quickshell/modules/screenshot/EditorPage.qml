pragma ComponentBehavior: Bound
import QtQuick
import "Annotations.js" as Draw

// The picture and its annotations, cut to what is exported. Everything in it keeps the coordinates
// of the desktop, so a region that is resized leaves its annotations where they were.
Item {
    id: page
    // The part that is shown: {x, y, width, height}.
    required property var piece
    // The pictures that make the whole: [{source, x, y, width, height}].
    required property var tiles
    property color background: "transparent"
    property var shapes: []
    property int writing: -1
    property real ratio: 1
    readonly property bool ready: {
        for (let index = 0; index < pictures.count; index++) {
            if (pictures.itemAt(index)?.status !== Image.Ready)
                return false;
        }
        return pictures.count > 0;
    }
    x: piece.x
    y: piece.y
    width: piece.width
    height: piece.height
    clip: true

    Item {
        id: sheet
        x: -page.piece.x
        y: -page.piece.y
        width: pictures.count ? page.tiles[0].x + page.tiles[0].width : 0
        height: pictures.count ? page.tiles[page.tiles.length - 1].y + page.tiles[page.tiles.length - 1].height : 0
        Rectangle {
            anchors.fill: parent
            color: page.background
        }
        Repeater {
            id: pictures
            model: page.tiles.length
            Image {
                required property int index
                readonly property var tile: page.tiles[index] ?? null
                x: tile?.x ?? 0
                y: tile?.y ?? 0
                width: tile?.width ?? 0
                height: tile?.height ?? 0
                source: tile ? "file://" + tile.source : ""
                cache: false
                // A mosaic reduces it a lot, and has to take every pixel into account.
                mipmap: true
            }
        }
    }
    Item {
        x: -page.piece.x
        y: -page.piece.y
        Repeater {
            // By number: with the list as the model, each stroke would make every item again.
            model: page.shapes.length
            AnnotationItem {
                required property int index
                shape: page.shapes[index] ?? Draw.NOTHING
                picture: sheet
                ratio: page.ratio
                writing: index === page.writing
            }
        }
    }
}
