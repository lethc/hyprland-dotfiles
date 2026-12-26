import QtQuick
import "../../core"

// A round icon button of a widget.
Rectangle {
    id: button
    property string symbol: ""
    property string label: ""
    property bool primary: false
    property real unit: 1
    signal clicked
    width: 26 * unit
    height: width
    radius: DesktopStyle.i3 ? 0 : width / 2
    color: primary ? Theme.alpha(Theme.accent, press.containsMouse ? .4 : .24) : press.containsMouse ? Theme.alpha(Theme.text, .14) : "transparent"
    Accessible.role: Accessible.Button
    Accessible.name: label
    Text {
        anchors.centerIn: parent
        text: button.symbol
        color: press.containsMouse || button.primary ? Theme.text : Theme.muted
        font.family: "Material Symbols Rounded"
        font.pixelSize: 18 * button.unit
    }
    MouseArea {
        id: press
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: button.clicked()
    }
}
