pragma ComponentBehavior: Bound
import QtQuick
import "../core"

// A button below the quick settings, with the same glass as the controls: round
// with only a symbol, a pill when it has a label too.
ChoiceChip {
    id: chip
    property string symbol: ""
    width: text ? face.implicitWidth + 28 : 36
    height: 36
    implicitHeight: 36
    contentItem: Item {
        Row {
            id: face
            anchors.centerIn: parent
            spacing: 6
            Text {
                visible: chip.symbol !== ""
                anchors.verticalCenter: parent.verticalCenter
                text: chip.symbol
                color: Theme.text
                font.family: "Material Symbols Rounded"
                font.pixelSize: 18
            }
            Text {
                visible: chip.text !== ""
                anchors.verticalCenter: parent.verticalCenter
                text: chip.text
                color: Theme.text
                font.family: Appearance.uiFont
                font.pixelSize: 12
            }
        }
    }
    padding: 0
    leftPadding: 0
    rightPadding: 0
    bottomPadding: 0
    topPadding: 0
    background: Rectangle {
        radius: DesktopStyle.i3 ? 0 : 18
        color: Appearance.panel
        border.width: chip.visualFocus ? 2 : 0
        border.color: Theme.accent
        SurfaceEdge {
            anchors.fill: parent
            radius: parent.radius
        }
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: chip.down ? Appearance.pressed : chip.hovered ? Appearance.hover : "transparent"
        }
    }
}
