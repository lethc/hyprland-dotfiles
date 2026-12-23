pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../core/BarInk.js" as Ink
import "../../widgets"

// The top of a screen in the preview of its Skyline bar (SettingsBarPreview): its wallpaper and,
// over it, the bar's material with the fade or the shadow that goes on below, at the size the
// preview draws the bar (`zoom`).
Item {
    id: backdrop

    property string output: ""
    // Height of the screen for each pixel of its width.
    property real ratio: 9 / 16
    property real zoom: 1
    property bool editing: false
    property var plan: ({dark: false, flip: false, scrim: 0})
    readonly property string material: BarBackdropState.material
    readonly property bool glass: material === "glass"
    readonly property color tint: plan.dark ? Theme.text : Theme.background
    readonly property var wallpaper: BarBackdropState.strips[output] ?? ({})

    Rectangle {
        anchors.fill: parent
        color: backdrop.wallpaper.color ? "#" + backdrop.wallpaper.color.replace(/^#/, "").slice(0, 6) : Theme.surfaceAlt
    }
    // Covers the screen from its centre, as the wallpaper daemon does; the top of it is seen.
    Image {
        id: picture
        width: parent.width
        height: Math.round(width * backdrop.ratio)
        source: backdrop.wallpaper.image ? "file://" + encodeURI(backdrop.wallpaper.image).replace(/#/g, "%23").replace(/\?/g, "%3F") : ""
        sourceSize: Qt.size(Math.ceil(width), Math.ceil(height))
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        smooth: true
    }
    // The compositor blurs what is behind a glass bar: a tiny copy, enlarged.
    Item {
        visible: backdrop.glass
        width: parent.width
        height: Math.round(Appearance.barHeight * backdrop.zoom)
        clip: true
        Image {
            width: picture.width
            height: picture.height
            source: backdrop.glass ? picture.source : ""
            sourceSize: Qt.size(48, Math.ceil(48 * backdrop.ratio))
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            smooth: true
        }
    }
    Item {
        width: parent.width / backdrop.zoom
        height: parent.height / backdrop.zoom
        scale: backdrop.zoom
        transformOrigin: Item.TopLeft

        BarSurface {
            id: surface
            width: parent.width
            height: Appearance.barHeight
            editing: backdrop.editing
            material: backdrop.material
            scrim: backdrop.plan.scrim
            tint: backdrop.tint
        }
        BarFadeFill {
            y: surface.height
            width: parent.width
            height: Ink.fadeReach
            visible: backdrop.glass || backdrop.material === "gradient"
            from: backdrop.glass ? 0 : surface.height
            total: Ink.fadeReach + from
            strength: backdrop.glass ? Ink.glassShadow : Ink.fadeTop(backdrop.plan.scrim, surface.height)
            tint: backdrop.tint
        }
    }
}
