pragma ComponentBehavior: Bound
import QtQuick
import "../core"

Item {
    id: gauge
    property real percentage: -1
    property bool labelVisible: true
    readonly property bool available: Number.isFinite(percentage) && percentage >= 0
    property real animatedValue: available ? Math.min(100, percentage) : 0
    implicitWidth: 70
    implicitHeight: 70
    onAnimatedValueChanged: ring.requestPaint()
    Behavior on animatedValue { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
    Canvas {
        id: ring
        anchors.fill: parent
        onPaint: {
            const c = getContext("2d"); c.reset();
            const radius = Math.min(width, height) / 2 - 5;
            c.lineWidth = 5; c.lineCap = "round";
            c.strokeStyle = Appearance.hover;
            c.beginPath(); c.arc(width/2, height/2, radius, 0, 2*Math.PI); c.stroke();
            if (gauge.available && gauge.animatedValue > 0) {
                c.strokeStyle = Theme.accent;
                c.beginPath(); c.arc(width/2, height/2, radius, -Math.PI/2, -Math.PI/2 + gauge.animatedValue/100*2*Math.PI); c.stroke();
            }
        }
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
    }
    onAvailableChanged: ring.requestPaint()
    Text {
        visible: gauge.labelVisible
        anchors.centerIn: parent
        text: gauge.available ? Math.round(gauge.percentage) + "%" : "—"
        color: Theme.text
        font.family: Appearance.uiFont; font.pixelSize: 17; font.bold: true
    }
    Connections { target: Theme; function onColorsChanged() { ring.requestPaint(); } }
}
