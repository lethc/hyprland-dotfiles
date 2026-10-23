pragma ComponentBehavior: Bound
import QtQuick
import "../core"

Item {
    id: metric

    property color ink: Theme.text
    property string label: ""
    property string symbol: "memory"
    property string tooltipText: ""
    property real value: 0

    signal clicked

    implicitHeight: Appearance.barControlHeight
    implicitWidth: content.implicitWidth + 6

    onValueChanged: ring.requestPaint()
    onInkChanged: ring.requestPaint()

    Rectangle {
        anchors.fill: parent
        color: hover.containsMouse ? Appearance.hover : "transparent"
        radius: 4

        Behavior on color {
            ColorAnimation {
                duration: 140
            }
        }
    }
    Row {
        id: content

        anchors.centerIn: parent
        spacing: 4

        Item {
            height: 18
            width: 18

            Canvas {
                id: ring

                anchors.fill: parent

                onPaint: {
                    const c = getContext("2d");
                    c.reset();
                    c.lineWidth = 1.5;
                    c.lineCap = "round";
                    c.strokeStyle = Appearance.hover;
                    c.beginPath();
                    c.arc(9, 9, 7.5, 0, Math.PI * 2);
                    c.stroke();
                    const v = isFinite(metric.value) ? Math.max(0, Math.min(1, metric.value)) : 0;
                    if (v > 0) {
                        c.strokeStyle = metric.ink;
                        c.beginPath();
                        c.arc(9, 9, 7.5, -Math.PI / 2, -Math.PI / 2 + v * Math.PI * 2);
                        c.stroke();
                    }
                }
            }
            Text {
                anchors.centerIn: parent
                color: Theme.text
                font.family: "Material Symbols Rounded"
                font.pixelSize: 10
                text: metric.symbol
            }
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.text
            font.family: "Google Sans Flex"
            font.pixelSize: 12
            text: metric.label
        }
    }
    BarTooltip {
        target: metric
        text: metric.tooltipText
        hovered: hover.containsMouse && !hover.pressed
    }
    Connections {
        function onColorsChanged() {
            ring.requestPaint();
        }

        target: Theme
    }
    MouseArea {
        id: hover

        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        hoverEnabled: true

        onClicked: metric.clicked()
    }
}
