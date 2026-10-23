pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import Quickshell.Io
import "../core"

// Read the original SVG path and brand color once per bar. Render its geometry
// with a live fill, so changing palettes never needs a generated image/cache.
Item {
    id: logo

    property color brandColor: Theme.accent
    readonly property color ink: AppearanceSettings.archLogoMode === "original" ? brandColor : Theme.accent
    property string svgPath: ""
    property var viewBox: [0, 0, 1, 1]

    implicitHeight: 16
    implicitWidth: 16
    objectName: "arch-logo"

    FileView {
        blockLoading: true
        path: Paths.archLogo

        onLoaded: {
            const svg = text();
            const path = svg.match(/<path\b[^>]*\bd="([^"]+)"/);
            const fill = svg.match(/<path\b[^>]*\bfill="([^"]+)"/);
            const box = svg.match(/viewBox="([^"]+)"/);
            if (path && fill && box) {
                logo.svgPath = path[1];
                logo.brandColor = fill[1];
                logo.viewBox = box[1].trim().split(/\s+/).map(Number);
            }
        }
    }
    Item {
        height: logo.viewBox[3]
        scale: Math.min(logo.width / width, logo.height / height)
        transformOrigin: Item.TopLeft
        width: logo.viewBox[2]

        Shape {
            preferredRendererType: Shape.CurveRenderer
            x: -logo.viewBox[0]
            y: -logo.viewBox[1]

            ShapePath {
                fillColor: logo.ink
                fillRule: ShapePath.OddEvenFill
                strokeWidth: -1

                PathSvg {
                    path: logo.svgPath
                }
            }
        }
    }
}
