pragma ComponentBehavior: Bound
import QtQuick
import Quickshell

Image {
    id: icon

    property bool failed: false
    property string iconSource: ""

    fillMode: Image.PreserveAspectFit
    source: failed || !iconSource ? Quickshell.iconPath("application-x-executable") : iconSource

    onIconSourceChanged: failed = false
    onStatusChanged: if (status === Image.Error && !failed)
        failed = true
}
