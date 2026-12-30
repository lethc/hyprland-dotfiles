pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "../core"

Image {
    id: icon

    property bool failed: false
    property string iconSource: ""
    readonly property string themedSource: Theme.themedIcon(iconSource)
    onThemedSourceChanged: failed = false

    // Keep downscaled theme artwork smooth in every application-icon view.
    smooth: true
    mipmap: true
    fillMode: Image.PreserveAspectFit
    // An SVG is otherwise drawn at the size it declares, 24 px in some themes, and then stretched.
    sourceSize: Qt.size(192, 192)
    source: failed || !iconSource ? Quickshell.iconPath("application-x-executable") : themedSource

    onIconSourceChanged: failed = false
    onStatusChanged: if (status === Image.Error && !failed)
        failed = true
}
