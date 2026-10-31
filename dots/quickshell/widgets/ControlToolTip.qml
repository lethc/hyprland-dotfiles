pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../core"

// Item popups avoid native tooltip styling and keep the same rounded material
// in both the control panel and the gallery.
ToolTip {
    id: tip
    popupType: Popup.Item
    padding: 10
    margins: 8
    delay: 650
    focus: false
    modal: false
    implicitHeight: label.implicitHeight + topPadding + bottomPadding
    implicitWidth: Math.min(280, label.implicitWidth + leftPadding + rightPadding)
    contentItem: Text {
        id: label
        text: tip.text
        textFormat: Text.PlainText
        font.family: "Google Sans Flex"
        font.pixelSize: 12
        color: Theme.text
        wrapMode: Text.Wrap
    }
    background: Rectangle {
        radius: DesktopStyle.deepin ? 6 : 12
        color: Theme.alpha(Theme.background, 1)
        border.width: 0
        SurfaceEdge {
            anchors.fill: parent
            radius: parent.radius
            strength: .8
        }
    }
    enter: Transition {
        NumberAnimation {
            property: "opacity"
            from: 0
            to: 1
            duration: 100
        }
    }
    exit: Transition {
        NumberAnimation {
            property: "opacity"
            from: 1
            to: 0
            duration: 80
        }
    }
}
