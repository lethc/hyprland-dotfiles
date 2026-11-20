pragma ComponentBehavior: Bound
import QtQuick
import "../core"
import "../core/NetworkRate.js" as Rate

Item {
    id: chart
    property var samples: []
    property var secondarySamples: []
    property real maximum: 100
    property bool networkUnits: false
    onSamplesChanged: plot.requestPaint()
    onSecondarySamplesChanged: plot.requestPaint()
    onMaximumChanged: plot.requestPaint()
    Repeater {
        model: [1, 0.5, 0]
        Text {
            required property real modelData
            text: chart.networkUnits ? Rate.format(modelData * chart.maximum) : modelData * 100 + "%"
            x: 0; y: (1 - modelData) * (chart.height - 14)
            color: Theme.muted
            font.family: "Google Sans Flex"; font.pixelSize: 9
        }
    }
    Canvas {
        id: plot
        x: chart.networkUnits ? 64 : 34
        y: 7; width: parent.width - x; height: parent.height - 14
        onPaint: {
            const c = getContext("2d"); c.reset();
            c.lineWidth = 1; c.strokeStyle = Appearance.divider;
            for (const fraction of [0, .5, 1]) {
                c.beginPath(); c.moveTo(0, fraction*height); c.lineTo(width, fraction*height); c.stroke();
            }
            const step = width / 59;
            function drawSeries(values, ink, shaded) {
                let segment = [];
                function drawSegment() {
                    if (!segment.length)
                        return;
                    if (shaded) {
                        c.beginPath(); c.moveTo(segment[0].x, height);
                        for (const p of segment) c.lineTo(p.x, p.y);
                        c.lineTo(segment[segment.length - 1].x, height); c.closePath();
                        c.fillStyle = Appearance.selection; c.fill();
                    }
                    c.beginPath(); c.moveTo(segment[0].x, segment[0].y);
                    for (const p of segment) c.lineTo(p.x, p.y);
                    c.strokeStyle = ink; c.lineWidth = 2; c.stroke();
                    const end = segment[segment.length - 1];
                    c.beginPath(); c.arc(end.x, end.y, 2.5, 0, 2 * Math.PI); c.fillStyle = ink; c.fill();
                    segment = [];
                }
                for (let i = 0; i < values.length; i++) {
                    if (typeof values[i] !== "number") {
                        drawSegment();
                        continue;
                    }
                    segment.push({x: (60 - values.length + i) * step, y: (1 - values[i] / chart.maximum) * height});
                }
                drawSegment();
            }
            drawSeries(chart.samples, Theme.accent, true);
            if (chart.secondarySamples.length) {
                c.setLineDash([4, 3]);
                drawSeries(chart.secondarySamples, Theme.cyan, false);
                c.setLineDash([]);
            }
        }
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
    }
    Connections { target: Theme; function onColorsChanged() { plot.requestPaint(); } }
}
