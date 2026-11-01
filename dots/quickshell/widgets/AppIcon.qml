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

    fillMode: Image.PreserveAspectFit
    source: failed || !iconSource ? Quickshell.iconPath("application-x-executable") : themedSource

    onIconSourceChanged: failed = false
    onStatusChanged: if (status === Image.Error && !failed)
        failed = true
}
