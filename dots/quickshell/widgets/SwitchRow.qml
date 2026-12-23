import QtQuick
import "../core"

// A line of a panel with a symbol, a name and a switch; a click anywhere on it flips it.
Rectangle {
    id: row
    property string symbol: ""
    property string label: ""
    property bool on: false
    signal flipped

    color: rowMouse.containsMouse ? Appearance.hover : Appearance.control
    height: 32
    radius: DesktopStyle.i3 ? 0 : 5
    width: parent.width

    Text {
        anchors.verticalCenter: parent.verticalCenter
        x: 6
        color: rowMouse.containsMouse ? Theme.selectionInk : Theme.accent
        font.family: "Material Symbols Rounded"
        font.pixelSize: 20
        text: row.symbol
    }
    Text {
        anchors.verticalCenter: parent.verticalCenter
        x: 34
        width: parent.width - x - 56
        color: Theme.text
        elide: Text.ElideRight
        font.family: Appearance.uiFont
        font.pixelSize: 12
        text: row.label
    }
    DesktopSwitch {
        id: rowSwitch
        objectName: row.objectName + "-switch"
        anchors.right: parent.right
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        checked: row.on
        enabled: !Theme.busy
        Accessible.name: row.label
        onToggled: {
            row.flipped();
            // Only the saved state is shown, also when the change fails.
            checked = Qt.binding(() => row.on);
        }
    }
    MouseArea {
        id: rowMouse
        anchors.fill: parent
        anchors.rightMargin: 48
        cursorShape: Qt.PointingHandCursor
        enabled: !Theme.busy
        hoverEnabled: true
        onClicked: row.flipped()
    }
}
