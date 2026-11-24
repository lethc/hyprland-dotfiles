pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Controls
import "../../core"

// A palette thumbnail drawn from its own colours: wallpaper, a window with
// an accent title and a dock of swatches.
AbstractButton {
    id: card
    required property var profile
    property bool selected: false
    property var colors: ({})
    readonly property string file: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/hypr/theme/palettes/" + profile.id + ".json"
    function c(name, fallback) {
        return colors[name] || fallback;
    }
    width: 150
    height: 128
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    Accessible.name: profile.name || profile.id
    Keys.onReturnPressed: clicked()
    FileView {
        path: card.file
        blockLoading: true
        printErrors: false
        onLoaded: {
            try { card.colors = JSON.parse(text()).colors || {}; } catch (e) {}
        }
    }
    background: Item {}
    contentItem: Column {
        spacing: 8
        Rectangle {
            width: card.width
            height: 92
            radius: DesktopStyle.i3 ? 0 : 10
            color: card.c("background", "#222")
            border.width: card.selected ? 2 : card.visualFocus || card.hovered ? 1 : 0
            border.color: card.selected ? Theme.accent : Appearance.hairline
            clip: true
            Rectangle {
                x: 14
                y: 12
                width: parent.width * .62
                height: 46
                radius: DesktopStyle.i3 ? 0 : 6
                color: card.c("surface", "#333")
                Rectangle { x: 8; y: 8; width: 26; height: 4; radius: DesktopStyle.i3 ? 0 : 2; color: card.c("accent", "#48f") }
                Rectangle { x: 8; y: 18; width: parent.width - 16; height: 3; radius: DesktopStyle.i3 ? 0 : 1.5; color: Qt.alpha(card.c("text", "#fff"), .5) }
                Rectangle { x: 8; y: 25; width: parent.width * .6; height: 3; radius: DesktopStyle.i3 ? 0 : 1.5; color: Qt.alpha(card.c("text", "#fff"), .3) }
            }
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height - 24
                width: swatches.width + 12
                height: 16
                radius: DesktopStyle.i3 ? 0 : 6
                color: card.c("surfaceAlt", "#2a2a2a")
                Row {
                    id: swatches
                    anchors.centerIn: parent
                    spacing: 4
                    Repeater {
                        model: ["accent", "red", "yellow", "green", "blue", "purple"]
                        Rectangle {
                            required property string modelData
                            width: 9
                            height: 9
                            radius: DesktopStyle.i3 ? 0 : 3
                            color: card.c(modelData, "#888")
                        }
                    }
                }
            }
            Rectangle {
                visible: card.selected
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 6
                width: 20
                height: 20
                radius: DesktopStyle.i3 ? 0 : 10
                color: Theme.accent
                Text {
                    anchors.centerIn: parent
                    text: "check"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 15
                    color: Theme.onAccent
                }
            }
        }
        Text {
            width: card.width
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: card.profile.name || card.profile.id
            color: card.selected ? Theme.accent : Theme.text
            font.family: Appearance.uiFont
            font.pixelSize: 12
        }
    }
}
