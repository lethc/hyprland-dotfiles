pragma ComponentBehavior: Bound
import Quickshell.Wayland
import QtQuick
import "../../core"
import "../../widgets"

// A single window frame in GPU memory, with no monitor screenshot or disk cache.
Item {
    id: thumbnail
    objectName: "dock-window-thumbnail"
    required property var captureSource
    required property string appIcon
    readonly property bool hasPreview: frame.hasContent
    readonly property real aspect: frame.hasContent && frame.sourceSize.height > 0 && frame.sourceSize.width > 0 ? frame.sourceSize.width / frame.sourceSize.height : 1.6

    Rectangle {
        id: windowFrame
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -2
        width: Math.max(1, Math.min(Math.max(1, thumbnail.width - 2), Math.max(1, thumbnail.height - 8) * thumbnail.aspect))
        height: width / thumbnail.aspect
        radius: DesktopStyle.i3 ? 0 : 3
        color: Theme.surfaceAlt
        clip: true
        ScreencopyView {
            id: frame
            anchors.fill: parent
            captureSource: thumbnail.captureSource
            live: false
            paintCursor: false
            visible: hasContent
        }
        Text {
            anchors.centerIn: parent
            visible: !frame.hasContent
            font.family: "Material Symbols Rounded"
            font.pixelSize: Math.min(24, parent.height - 4)
            text: "window"
            color: Theme.muted
        }
        SurfaceEdge {
            anchors.fill: parent
            radius: DesktopStyle.i3 ? 0 : 3
            strength: .8
        }
    }
    Rectangle {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        width: Math.max(14, Math.round(thumbnail.width * 0.42))
        height: width
        radius: width * 0.27
        color: Theme.surface
        border.width: 0
        SurfaceEdge {
            anchors.fill: parent
            radius: parent.radius
            strength: .8
        }
        AppIcon {
            anchors.fill: parent
            anchors.margins: 1
            iconSource: thumbnail.appIcon
            smooth: true
        }
    }
}
