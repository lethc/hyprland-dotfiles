pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../core"

Button {
    id: handle
    property string symbol: "chevron_right"
    property string hint: ""
    implicitWidth: 24
    implicitHeight: 24
    padding: 0
    Accessible.name: hint
    background: Rectangle {
        radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? Appearance.controlRadius : Math.min(width, height) / 2)
        border.width: DesktopStyle.kali ? 1 : 0
        border.color: handle.activeFocus ? Theme.accent : Theme.border
        color: Theme.alpha(handle.down ? Theme.surface : Theme.surfaceAlt, 1)
        SurfaceEdge {
            anchors.fill: parent
            radius: parent.radius
            strength: .8
            visible: !DesktopStyle.kali
        }
    }
    contentItem: Text {
        text: handle.symbol
        font.family: "Material Symbols Rounded"
        font.pixelSize: 15
        color: Theme.text
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
    ControlToolTip {
        parent: handle
        text: handle.hint
        visible: handle.hovered && text.length > 0
    }
}
