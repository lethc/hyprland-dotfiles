pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../core"

// A compact drop-down for SettingsRow. `options` is [{value, label}];
// `picked(value)` fires only when the user chooses an entry.
ComboBox {
    id: picker
    property var options: []
    property var value
    signal picked(var value)
    // Wide enough for the chosen label, within reason.
    width: Math.max(200, Math.min(280, label.advanceWidth + 40))
    height: 30
    model: options
    textRole: "label"
    valueRole: "value"
    currentIndex: options.findIndex(option => option.value === picker.value)
    displayText: currentIndex >= 0 ? options[currentIndex].label : String(value ?? "")
    font.family: Appearance.uiFont
    font.pixelSize: 12
    onActivated: index => picker.picked(picker.options[index].value)
    background: Rectangle {
        radius: DesktopStyle.i3 ? 0 : 8
        color: picker.down ? Appearance.pressed : picker.hovered ? Appearance.hover : "transparent"
        border.width: picker.visualFocus ? 1 : 0
        border.color: Theme.accent
    }
    TextMetrics {
        id: label
        font: picker.font
        text: picker.displayText
    }
    contentItem: Text {
        leftPadding: 10
        rightPadding: 26
        text: picker.displayText
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignRight
        verticalAlignment: Text.AlignVCenter
        color: Theme.text
        font: picker.font
    }
    indicator: Text {
        x: picker.width - width - 6
        anchors.verticalCenter: parent.verticalCenter
        text: "expand_more"
        font.family: "Material Symbols Rounded"
        font.pixelSize: 18
        color: Theme.muted
    }
    delegate: ItemDelegate {
        id: option
        required property var modelData
        required property int index
        width: ListView.view ? ListView.view.width : picker.width
        height: 32
        highlighted: picker.highlightedIndex === index
        contentItem: Row {
            spacing: 6
            Text {
                width: 16
                anchors.verticalCenter: parent.verticalCenter
                text: option.modelData.value === picker.value ? "check" : ""
                font.family: "Material Symbols Rounded"
                font.pixelSize: 16
                color: option.highlighted ? Appearance.menuAccentInk : Theme.accent
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: option.width - 44
                text: option.modelData.label
                elide: Text.ElideRight
                color: option.highlighted ? Appearance.menuAccentInk : Theme.text
                font.family: Appearance.uiFont
                font.pixelSize: 12
            }
        }
        background: Rectangle {
            radius: DesktopStyle.i3 ? 0 : 6
            color: option.highlighted ? Theme.accent : "transparent"
        }
    }
    popup: Popup {
        y: picker.height + 4
        x: picker.width - width
        width: Math.max(picker.width, 210)
        implicitHeight: Math.min(contentItem.implicitHeight + 12, 300)
        padding: 6
        contentItem: ListView {
            clip: true
            implicitHeight: contentHeight
            model: picker.popup.visible ? picker.delegateModel : null
            currentIndex: picker.highlightedIndex
            ScrollIndicator.vertical: ScrollIndicator {}
        }
        background: Rectangle {
            radius: DesktopStyle.i3 ? 0 : 10
            color: Theme.surface
            border.width: 1
            border.color: Appearance.hairline
        }
    }
}
