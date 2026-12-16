pragma ComponentBehavior: Bound
import QtQuick
import "../core"

Item {
    id: metric

    property color ink: Theme.text
    property string label: ""
    property string metricKey: "ram"
    property string title: "RAM"
    readonly property bool compact: AppearanceSettings.systemStatsMode !== "rings"
    property string symbol: "memory"
    property string tooltipText: ""
    property real value: 0

    signal rightClicked
    signal clicked

    implicitHeight: Appearance.barControlHeight
    implicitWidth: (compact ? Math.max(compactTitle.implicitWidth, compactValue.implicitWidth) : content.implicitWidth) + 8

    onValueChanged: ring.requestPaint()
    onInkChanged: ring.requestPaint()

    Rectangle {
        anchors.fill: parent
        color: hover.pressed ? Appearance.pressed : hover.containsMouse ? Appearance.hover : "transparent"
        // Same shape as BarTile, so every bar button highlights alike.
        radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 3 : DesktopStyle.deepin ? 4 : height / 2)

        SurfaceEdge {
            anchors.fill: parent
            radius: parent.radius
            strength: .5
            visible: !DesktopStyle.kali && !DesktopStyle.deepin && hover.containsMouse
        }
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
        visible: !metric.compact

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
                renderType: Text.CurveRendering
                anchors.centerIn: parent
                color: Theme.text
                font.family: "Material Symbols Rounded"
                font.pixelSize: 10
                text: metric.symbol
            }
        }
        Text {
            renderType: Text.CurveRendering
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.text
            font.family: Appearance.uiFont
            font.pixelSize: 12
            text: metric.label
        }
    }
    Column {
        anchors.centerIn: parent
        visible: metric.compact
        spacing: -1
        Text {
            renderType: Text.CurveRendering
            id: compactTitle
            anchors.horizontalCenter: parent.horizontalCenter
            text: metric.title
            color: Theme.muted
            font.family: Appearance.uiFont
            font.pixelSize: 8
            font.bold: true
        }
        Text {
            renderType: Text.CurveRendering
            id: compactValue
            anchors.horizontalCenter: parent.horizontalCenter
            text: metric.label
            color: Theme.text
            font.family: Appearance.uiFont
            font.pixelSize: 11
            font.bold: true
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
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: event => {
            if (event.button === Qt.RightButton)
                metric.rightClicked();
            else
                metric.clicked();
        }
    }
}
