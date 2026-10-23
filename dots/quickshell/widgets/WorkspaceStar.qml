pragma ComponentBehavior: Bound
import QtQuick
import "../core"

// The existing four-point SVG path, painted with the current contrast color.
Canvas {
    id: star

    property color ink: Theme.onAccent

    onHeightChanged: requestPaint()
    onInkChanged: requestPaint()
    onPaint: {
        const c = getContext("2d");
        c.reset();
        c.scale(width / 24, height / 24);
        c.beginPath();
        c.moveTo(12, 0);
        c.bezierCurveTo(10.4, 8.4, 8.4, 10.4, 0, 12);
        c.bezierCurveTo(8.4, 13.6, 10.4, 15.6, 12, 24);
        c.bezierCurveTo(13.6, 15.6, 15.6, 13.6, 24, 12);
        c.bezierCurveTo(15.6, 10.4, 13.6, 8.4, 12, 0);
        c.closePath();
        c.fillStyle = ink;
        c.fill();
    }
    onWidthChanged: requestPaint()
}
