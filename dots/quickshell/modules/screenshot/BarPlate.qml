pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../widgets"

// The body of a bar over a frozen screen. It is nearly opaque: nothing blurs what is under it.
Rectangle {
    id: plate
    default property alias content: row.data
    property alias spacing: row.spacing
    readonly property bool hovered: hover.hovered
    implicitWidth: row.implicitWidth + 12
    implicitHeight: row.implicitHeight + 10
    width: implicitWidth
    height: implicitHeight
    radius: DesktopStyle.i3 ? 0 : Math.min(14, Appearance.panelRadius)
    color: Theme.alpha(Theme.background, .95)
    border.width: DesktopStyle.i3 ? 1 : 0
    border.color: Theme.border
    SurfaceEdge {
        anchors.fill: parent
        radius: plate.radius
        visible: !DesktopStyle.i3
    }
    // What is under the bar gets nothing from it.
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        onWheel: wheel => wheel.accepted = true
    }
    HoverHandler {
        id: hover
    }
    Row {
        id: row
        anchors.centerIn: parent
        spacing: 2
    }
}
