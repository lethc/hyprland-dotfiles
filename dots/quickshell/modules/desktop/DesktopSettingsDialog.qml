pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import "../../core"
import "../../widgets"

// Compact floating dialog; shares the "Quickshell Settings" float/centre rule.
FloatingWindow {
    id: dialog

    required property var store

    function show() {
        visible = true;
        Qt.callLater(() => surface.forceActiveFocus());
    }

    title: "Quickshell Settings"
    visible: false
    color: "transparent"
    implicitWidth: content.implicitWidth
    implicitHeight: content.implicitHeight
    minimumSize: Qt.size(content.implicitWidth, 300)
    onClosed: visible = false

    GlassSurface {
        id: surface
        anchors.fill: parent
        radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 6 : DesktopStyle.deepin ? 12 : 16)
        color: Theme.alpha(Theme.background, .97)
        focus: true
        Keys.onEscapePressed: dialog.visible = false

        DesktopSettingsContent {
            id: content
            anchors.fill: parent
            store: dialog.store
            onCloseRequested: dialog.visible = false
            onMoveRequested: dialog.startSystemMove()
        }
    }
}
