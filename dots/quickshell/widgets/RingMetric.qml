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
    // On the glass of the Skyline bar: the icon and the number, and the glass shows the value.
    // The "mix" theme only has a column, beside those of the other metrics.
    property bool tiled: false
    readonly property bool column: tiled && compact && Appearance.barLook === "mix"
    readonly property bool cell: tiled && compact && !column
    readonly property bool known: isFinite(value) && label !== "—"
    readonly property color tone: known && value >= .9 ? Theme.orange : Theme.text
    property string symbol: "memory"
    property string tooltipText: ""
    property real value: 0

    signal rightClicked
    signal clicked

    implicitHeight: Appearance.barControlHeight
    implicitWidth: column ? 10 : cell ? cellContent.implicitWidth + (Appearance.barIslands ? 6 : 12) : (compact ? Math.max(compactTitle.implicitWidth, compactValue.implicitWidth) : content.implicitWidth) + 8

    onValueChanged: ring.requestPaint()
    onInkChanged: ring.requestPaint()

    BarPlate {
        id: plate
        visible: metric.tiled && !metric.column
        bare: Appearance.barIslands
        hovered: hover.containsMouse
        level: metric.cell && metric.known ? metric.value : -1
        pressed: hover.pressed
        tone: metric.tone
    }
    Rectangle {
        visible: metric.column
        y: 4
        width: parent.width
        height: 12
        radius: 2
        color: Theme.alpha(Theme.text, hover.containsMouse ? .30 : .16)

        Rectangle {
            readonly property real share: metric.known ? Math.max(0, Math.min(1, metric.value)) : 0
            anchors.bottom: parent.bottom
            width: parent.width
            height: metric.known ? Math.max(2, Math.round(12 * share)) : 0
            radius: 2
            color: Qt.alpha(metric.tone, .80)
        }
    }
    Row {
        id: cellContent

        anchors.centerIn: parent
        anchors.verticalCenterOffset: plate.lined ? -1 : 0
        height: parent.height
        spacing: 3
        visible: metric.cell

        Text {
            height: parent.height
            verticalAlignment: Text.AlignVCenter
            renderType: Text.CurveRendering
            color: metric.tone
            font.family: "Material Symbols Rounded"
            font.pixelSize: Appearance.barIslands ? 14 : 13
            text: metric.symbol
        }
        Text {
            // Room for any two digits: the bar would shift with each reading of the CPU.
            width: Math.max(Math.ceil(implicitWidth), Math.ceil(digits.advanceWidth) + 1)
            height: parent.height
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            renderType: Text.CurveRendering
            color: Theme.text
            font: digits.font
            text: metric.label.replace("%", "")
        }
        TextMetrics {
            id: digits
            font.family: Appearance.uiFont
            font.pixelSize: 11
            font.bold: true
            text: "00"
        }
    }
    Rectangle {
        anchors.fill: parent
        visible: !metric.tiled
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
        visible: metric.compact && !metric.tiled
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
