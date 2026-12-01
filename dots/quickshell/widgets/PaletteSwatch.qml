pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick
import "../core"

// A tiny preview of one palette, read from its own file: the background with
// a selected row and a strip of accent, text, green and red.
Rectangle {
    id: swatch
    property string paletteId: ""
    // Colours given directly (a wallpaper alternative) instead of a palette file.
    property var preview: null
    property var colors: ({})
    function c(name, fallback) {
        return (preview || colors)[name] || fallback;
    }
    readonly property string file: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/hypr/theme/palettes/" + paletteId + ".json"

    width: 36
    height: 28
    radius: DesktopStyle.i3 ? 0 : 5
    color: c("background", "#222")
    border.width: 1
    border.color: c("border", "#444")
    clip: true

    FileView {
        path: swatch.paletteId && !swatch.preview ? swatch.file : ""
        blockLoading: true
        printErrors: false
        // The adaptive palette is rewritten when the wallpaper changes.
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                swatch.colors = JSON.parse(text()).colors || {};
            } catch (e) {}
        }
    }
    Rectangle {
        x: 4
        y: 4
        width: parent.width - 8
        height: 9
        radius: DesktopStyle.i3 ? 0 : 2
        color: swatch.c("selection", "#345")
        Rectangle {
            x: 3
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width * .55
            height: 2
            color: swatch.c("text", "#fff")
        }
    }
    Row {
        x: 4
        y: parent.height - 11
        spacing: 2
        Repeater {
            model: ["accent", "text", "green", "red"]
            Rectangle {
                required property string modelData
                width: (swatch.width - 8 - 6) / 4
                height: 7
                radius: DesktopStyle.i3 ? 0 : 1.5
                color: swatch.c(modelData, "#888")
            }
        }
    }
}
