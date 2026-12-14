pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../widgets"

// The dock tile of the folder stack: the folder's icon, its three most recent
// files piled up ("Stack"), or a collapse arrow while the stack is open.
Item {
    id: pile

    required property var dockWindow
    required property string folderIcon
    readonly property var previews: DockConfig.stackDisplay === "stack" ? dockWindow.stack.items.slice(0, 3) : []
    readonly property bool open: dockWindow.stackOpen

    AppIcon {
        anchors.fill: parent
        iconSource: pile.dockWindow.desktop.appIcon(pile.folderIcon)
        visible: !pile.open && !pile.previews.length
    }
    Repeater {
        model: pile.open ? [] : pile.previews

        DockStackThumb {
            required property int index
            required property var modelData

            height: width
            item: modelData
            rotation: [0, -9, 8][index]
            width: pile.width * (index ? 0.78 : 0.86)
            x: (pile.width - width) / 2
            y: pile.height - height - index * pile.height * 0.1
            // The first file sits on top of the pile.
            z: 3 - index
        }
    }
    Rectangle {
        anchors.fill: parent
        anchors.margins: parent.width * 0.06
        color: Theme.alpha(Theme.text, 0.16)
        radius: DesktopStyle.i3 ? 0 : width * 0.24
        visible: pile.open

        Text {
            anchors.centerIn: parent
            color: Theme.text
            font.family: "Material Symbols Rounded"
            font.pixelSize: parent.width * 0.6
            text: DockConfig.horizontal ? "keyboard_arrow_down" : DockConfig.position === "left" ? "keyboard_arrow_left" : "keyboard_arrow_right"
        }
    }
}
