pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import "../core"

// Horizontal menu-bar battery: remaining fill, low-charge warning and charging bolt.
Item {
    id: battery

    property real percentage: 0
    property bool charging: false
    property bool plugged: false
    readonly property bool known: isFinite(percentage) && percentage >= 0
    readonly property real level: known ? Math.max(0, Math.min(1, percentage)) : 0
    readonly property bool critical: known && level <= 0.10 && !plugged && !charging
    readonly property color ink: critical ? Theme.red : Theme.text

    implicitWidth: 23
    implicitHeight: 12

    Rectangle {
        border.color: battery.ink
        border.width: 1
        color: "transparent"
        height: 10
        radius: DesktopStyle.i3 ? 0 : 2
        width: 20
        y: 1

        Rectangle {
            color: battery.ink
            height: 6
            radius: DesktopStyle.i3 ? 0 : 1
            visible: battery.known
            width: battery.charging ? 16 : Math.max(battery.level > 0 ? 1 : 0, 16 * battery.level)
            x: 2
            y: 2
        }
    }
    Rectangle {
        color: battery.ink
        height: 4
        opacity: 0.65
        radius: DesktopStyle.i3 ? 0 : 1
        width: 2
        x: 21
        y: 4
    }
    Shape {
        anchors.fill: parent
        visible: battery.charging

        ShapePath {
            fillColor: Theme.surface
            strokeWidth: -1
            startX: 11
            startY: 1

            PathLine {
                x: 6
                y: 7
            }
            PathLine {
                x: 10
                y: 7
            }
            PathLine {
                x: 9
                y: 11
            }
            PathLine {
                x: 15
                y: 5
            }
            PathLine {
                x: 11
                y: 5
            }
            PathLine {
                x: 11
                y: 1
            }
        }
    }
    Text {
        renderType: Text.CurveRendering
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: -1.5
        color: battery.ink
        font.family: Appearance.uiFont
        font.bold: true
        font.pixelSize: 8
        text: battery.known ? "!" : "–"
        visible: !battery.charging && (battery.critical || !battery.known)
    }
}
