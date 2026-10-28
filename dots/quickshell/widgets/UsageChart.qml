pragma ComponentBehavior: Bound
import QtQuick
import "../core"

Item {
    id: chart
    property var samples: []
    onSamplesChanged: plot.requestPaint()
    Repeater {
        model: [100, 50, 0]
        Text {
            required property int modelData
            text: modelData + "%"
            x: 0; y: (100-modelData)/100*(chart.height-14)
            color: Theme.muted
            font.family: "Google Sans Flex"; font.pixelSize: 9
        }
    }
    Canvas {
        id: plot
        x: 34; y: 7; width: parent.width-34; height: parent.height-14
        onPaint: {
            const c = getContext("2d"); c.reset();
            c.lineWidth = 1; c.strokeStyle = Appearance.divider;
            for (const fraction of [0, .5, 1]) {
                c.beginPath(); c.moveTo(0, fraction*height); c.lineTo(width, fraction*height); c.stroke();
            }
            const values = chart.samples;
            const step = width/59;
            let segment = [];
            function draw() {
                if (!segment.length) return;
                c.beginPath(); c.moveTo(segment[0].x, height);
                for (const p of segment) c.lineTo(p.x, p.y);
                c.lineTo(segment[segment.length-1].x, height); c.closePath();
                c.fillStyle = Appearance.selection; c.fill();
                c.beginPath(); c.moveTo(segment[0].x, segment[0].y);
                for (const p of segment) c.lineTo(p.x, p.y);
                c.strokeStyle = Theme.accent; c.lineWidth = 2; c.stroke();
                const end = segment[segment.length-1];
                c.beginPath(); c.arc(end.x, end.y, 2.5, 0, 2*Math.PI); c.fillStyle=Theme.accent; c.fill();
                segment = [];
            }
            for (let i=0; i<values.length; i++) {
                if (typeof values[i] !== "number") { draw(); continue; }
                segment.push({x: (60-values.length+i)*step, y: (1-values[i]/100)*height});
            }
            draw();
        }
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
    }
    Connections { target: Theme; function onColorsChanged() { plot.requestPaint(); } }
}
