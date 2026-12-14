pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import "../../core"

// A file as the stack draws it: its preview when there is one, else the theme
// icon of its type.
Item {
    id: thumb

    required property var item
    readonly property string preview: item?.thumb || item?.uri || ""
    readonly property bool showsPreview: preview !== "" && image.status !== Image.Error
    readonly property string themeIcon: {
        for (const name of item?.icons || []) {
            const path = Quickshell.iconPath(name, true);
            if (path)
                return path;
        }
        return Quickshell.iconPath(item?.dir ? "folder" : "text-x-generic");
    }

    Image {
        id: image

        anchors.fill: parent
        asynchronous: true
        fillMode: Image.PreserveAspectFit
        mipmap: true
        source: thumb.preview
        sourceSize.height: 192
        sourceSize.width: 192
        visible: thumb.showsPreview

        // A thin paper edge keeps dark or transparent previews visible.
        Rectangle {
            anchors.centerIn: parent
            border.color: Theme.alpha(Theme.text, 0.3)
            border.width: 1
            color: "transparent"
            height: image.paintedHeight
            visible: image.status === Image.Ready
            width: image.paintedWidth
        }
    }
    Image {
        anchors.fill: parent
        asynchronous: true
        fillMode: Image.PreserveAspectFit
        mipmap: true
        source: thumb.showsPreview ? "" : thumb.themeIcon
        sourceSize.height: 128
        sourceSize.width: 128
        visible: !thumb.showsPreview
    }
}
