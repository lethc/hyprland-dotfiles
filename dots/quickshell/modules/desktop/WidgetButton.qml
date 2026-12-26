import QtQuick
import "../../core"

// A round icon button of a widget, or a pill with a caption.
Rectangle {
    id: button
    property string symbol: ""
    property string caption: ""
    // A second line under the caption.
    property string detail: ""
    property string label: ""
    property bool primary: false
    property real unit: 1
    signal clicked
    width: caption ? words.implicitWidth + 28 * unit : 26 * unit
    height: (detail ? 36 : 26) * unit
    radius: DesktopStyle.i3 ? 0 : (detail ? 11 : 13) * unit
    color: primary ? Theme.alpha(Theme.accent, press.containsMouse ? .4 : .24) : press.containsMouse ? Theme.alpha(Theme.text, .14) : caption ? Theme.alpha(Theme.text, .07) : "transparent"
    Accessible.role: Accessible.Button
    Accessible.name: label || caption
    Text {
        visible: !button.caption
        anchors.centerIn: parent
        text: button.symbol
        color: press.containsMouse || button.primary ? Theme.text : Theme.muted
        font.family: "Material Symbols Rounded"
        font.pixelSize: 18 * button.unit
    }
    Text {
        id: words
        anchors.centerIn: parent
        anchors.verticalCenterOffset: button.detail ? -7 * button.unit : 0
        text: button.caption
        color: Theme.text
        font.family: Appearance.uiFont
        font.pixelSize: 12 * button.unit
    }
    Text {
        visible: !!button.detail
        anchors.centerIn: parent
        anchors.verticalCenterOffset: 8 * button.unit
        text: button.detail
        color: Theme.muted
        font.family: Appearance.uiFont
        font.pixelSize: 10 * button.unit
    }
    MouseArea {
        id: press
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: button.clicked()
    }
}
