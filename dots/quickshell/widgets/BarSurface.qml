pragma ComponentBehavior: Bound
import QtQuick
import "../core"
import "../core/BarInk.js" as Ink

// The bar's material. The Skyline bar is a fade (see BarFadeFill): the theme's background, strongest
// at the top edge of the screen and thinning out downwards, with no line where it ends; the strip
// that carries on below the bar is modules/bar/BarFadeTail.qml. Or it is a pane of glass
// (BarGlassLayers). The other styles keep their flat, blurred material and their two edge lines. Pointer handling and bar geometry belong to BarWindow.
Rectangle {
    id: surface
    property bool editing: false
    // The material to draw (the chosen one, unless the wallpaper refuses "none") and, over a
    // wallpaper that is light and dark by turns, the opacity the fade or the glass needs behind the
    // text so the ink stays readable (core/BarInk.js).
    property string material: AppearanceSettings.barMaterial
    property real scrim: 0
    // The colour of the fade or the glass: the theme's background, or its ink in the dark scheme.
    property color tint: Theme.background
    readonly property bool fading: DesktopStyle.skyline && material === "gradient"
    readonly property bool glassy: DesktopStyle.skyline && material === "glass"
    // "None" hides the entire material, including the edit tint and both edge lines; the i3 bar
    // paints its own plain black background.
    visible: !DesktopStyle.i3 && (!DesktopStyle.skyline || fading || glassy)
    implicitHeight: Appearance.barHeight
    // The flat material of the other styles.
    gradient: Gradient {
        GradientStop {
            position: 0
            color: DesktopStyle.skyline ? "transparent" : DesktopStyle.kali ? Appearance.bar : DesktopStyle.deepin ? Appearance.deepinTop : Theme.alpha(Theme.background, Appearance.light ? .78 : .76)
            Behavior on color {
                ColorAnimation {
                    duration: 180
                }
            }
        }
        GradientStop {
            position: 1
            color: DesktopStyle.skyline ? "transparent" : DesktopStyle.deepin ? Appearance.deepinBottom : Appearance.bar
            Behavior on color {
                ColorAnimation {
                    duration: 180
                }
            }
        }
    }
    BarFadeFill {
        anchors.fill: parent
        visible: surface.fading
        tint: surface.tint
        strength: Ink.fadeTop(surface.scrim, surface.height)
    }
    BarGlassLayers {
        anchors.fill: parent
        visible: surface.glassy
        base: surface.tint
        scrim: surface.scrim
    }
    Rectangle {
        anchors.fill: parent
        color: Theme.accent
        opacity: surface.editing ? .07 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: 150
            }
        }
    }
    Rectangle {
        anchors.top: parent.top
        width: parent.width
        height: 1
        visible: !DesktopStyle.skyline
        color: Theme.alpha(Theme.text, Appearance.light ? .06 : .10)
    }
    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: 1
        // The fade has no edge line; only the one that shows the bar is being edited.
        color: surface.editing ? Theme.alpha(Theme.accent, .8) : DesktopStyle.skyline ? "transparent" : Appearance.divider
        Behavior on color {
            ColorAnimation {
                duration: 150
            }
        }
    }
}
