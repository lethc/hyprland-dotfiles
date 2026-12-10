pragma ComponentBehavior: Bound
import QtQuick
import "../core"

// The content of the account control: the profile picture, laid out for the
// tile's shape. ControlTile loads it by URL so only this control needs it.
Item {
    id: face
    property var info: ({})
    property string shape: "square"
    readonly property bool circle: shape === "circle"
    readonly property bool stacked: shape === "square"
    UserAvatar {
        id: avatar
        width: face.circle ? Math.min(face.width, face.height) - 8 : face.stacked ? Math.min(88, face.height - 52) : face.height - 12
        height: width
        x: face.circle || face.stacked ? (face.width - width) / 2 : 6
        y: face.stacked ? (face.height - height - 28) / 2 : (face.height - height) / 2
        current: face.info.current === true
        // Previews are built while their panel is closed.
        Component.onCompleted: refresh()
    }
    Column {
        visible: !face.circle
        x: face.stacked ? 10 : avatar.x + avatar.width + 10
        y: face.stacked ? avatar.y + avatar.height + 9 : (face.height - height) / 2
        width: face.width - x - 10
        Text {
            width: parent.width
            text: face.info.name || ""
            textFormat: Text.PlainText
            elide: Text.ElideRight
            horizontalAlignment: face.stacked ? Text.AlignHCenter : Text.AlignLeft
            color: Theme.text
            font.family: Appearance.uiFont
            font.pixelSize: 13
            font.bold: true
        }
        Text {
            visible: !face.stacked
            width: parent.width
            text: face.info.subtitle || ""
            elide: Text.ElideRight
            color: Theme.muted
            font.family: Appearance.uiFont
            font.pixelSize: 11
        }
    }
}
