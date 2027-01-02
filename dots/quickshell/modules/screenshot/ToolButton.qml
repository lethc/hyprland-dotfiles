pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../widgets"

// A button of the bars of a screenshot: its symbol, its key under it and its name when it is pointed at.
Rectangle {
    id: button
    property string icon: ""
    property string key: ""
    property string label: ""
    property bool chosen: false
    // Opens the other tools of its family.
    property bool family: false
    property color ink: chosen ? Appearance.uiAccent : Appearance.uiText
    // The line under the symbol; the colour in use, for the palette.
    property color mark: "transparent"
    signal clicked
    signal more

    width: 34
    height: key ? 42 : 34
    radius: DesktopStyle.i3 ? 0 : Math.min(10, Math.max(4, Appearance.controlRadius))
    opacity: enabled ? 1 : .38
    color: area.pressed ? Appearance.pressed : chosen ? Appearance.uiSelection : area.containsMouse ? Appearance.uiHover : "transparent"
    Accessible.role: Accessible.Button
    Accessible.name: label
    Accessible.onPressAction: clicked()

    Text {
        id: symbol
        anchors.horizontalCenter: parent.horizontalCenter
        y: button.key ? 5 : (parent.height - height) / 2
        text: button.icon
        color: button.ink
        font.family: "Material Symbols Rounded"
        font.pixelSize: 20
    }
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 26
        width: 18
        height: 4
        radius: 2
        color: button.mark
        visible: button.mark.a > 0
        // A black one would not be seen on a dark bar.
        border.width: Theme.contrast(button.mark, Theme.background) < 1.6 ? 1 : 0
        border.color: Appearance.hairline
    }
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 2
        visible: !!button.key
        text: button.key
        color: button.chosen ? Appearance.uiAccent : Appearance.uiMuted
        font.family: Appearance.uiFont
        font.pixelSize: 9
    }
    // There is more in this one.
    Rectangle {
        visible: button.family
        x: parent.width - 9
        y: 20
        width: 4
        height: 4
        radius: 2
        color: button.chosen ? Appearance.uiAccent : Appearance.uiMuted
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => mouse.button === Qt.RightButton ? button.more() : button.clicked()
    }
    ControlToolTip {
        visible: area.containsMouse && !area.pressed && !!button.label
        text: button.key ? button.label + " (" + button.key + ")" : button.label
    }
}
