pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Wayland
import QtQuick
import "../core"
import "../widgets"

// The level of the volume or the brightness at the right edge: it fills upwards as it rises.
// It takes neither the pointer nor the keyboard.
PanelWindow {
    id: panel
    required property var state
    required property string outputName
    readonly property bool current: state.shown && state.output === outputName
    // Kept while it fades out, when `state` may already belong to another monitor.
    property int percentage: 0
    property string icon: ""
    property bool muted: false

    WlrLayershell.namespace: "quickshell-osd"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}
    anchors.right: true
    margins.right: 16
    implicitWidth: 52
    implicitHeight: 224
    visible: current || body.opacity > 0

    Binding {
        target: panel
        property: "percentage"
        value: panel.state.percentage
        when: panel.current
        restoreMode: Binding.RestoreNone
    }
    Binding {
        target: panel
        property: "icon"
        value: panel.state.icon
        when: panel.current
        restoreMode: Binding.RestoreNone
    }
    Binding {
        target: panel
        property: "muted"
        value: panel.state.muted
        when: panel.current
        restoreMode: Binding.RestoreNone
    }

    GlassSurface {
        id: body
        objectName: "osd-body"
        anchors.fill: parent
        radius: DesktopStyle.i3 ? 0 : DesktopStyle.kali ? 6 : 26
        opacity: panel.current ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: panel.current ? 90 : 220; easing.type: Easing.OutCubic } }

        Text {
            objectName: "osd-number"
            anchors.horizontalCenter: parent.horizontalCenter
            y: 14
            text: panel.percentage
            color: panel.muted ? Theme.muted : Theme.text
            font.family: Appearance.uiFont
            font.pixelSize: 13
            font.bold: true
            font.features: ({tnum: 1})
        }
        Rectangle {
            id: track
            anchors.horizontalCenter: parent.horizontalCenter
            y: 40
            width: 8
            height: parent.height - 40 - 48
            radius: DesktopStyle.i3 ? 0 : 4
            color: Appearance.divider
            Rectangle {
                objectName: "osd-fill"
                anchors.bottom: parent.bottom
                width: parent.width
                height: Math.round(track.height * Math.max(0, Math.min(1, panel.percentage / 100)))
                radius: parent.radius
                // Past 100 % the sound is amplified and may distort.
                color: panel.muted ? Theme.muted : panel.percentage > 100 ? Theme.orange : Theme.accent
                Behavior on height { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
            }
        }
        Text {
            objectName: "osd-icon"
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 13
            text: panel.icon
            color: panel.muted ? Theme.muted : Theme.text
            font.family: "Material Symbols Rounded"
            font.pixelSize: 22
        }
    }
}
