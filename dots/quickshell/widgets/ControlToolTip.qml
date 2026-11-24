pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../core"

// Item popups avoid native tooltip styling and keep the same rounded material
// in both the control panel and the gallery.
ToolTip {
    id: tip
    popupType: Popup.Item
    padding: DesktopStyle.deepin ? 6 : 10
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
        font.family: Appearance.uiFont
        font.pixelSize: 12
        color: Theme.text
        wrapMode: Text.Wrap
    }
    background: MenuSurface {
        radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 4 : DesktopStyle.deepin ? 6 : 12)
        legacyColor: Theme.alpha(Theme.background, 1)
        legacyEdgeStrength: .8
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
