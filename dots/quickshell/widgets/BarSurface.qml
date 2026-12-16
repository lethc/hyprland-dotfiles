pragma ComponentBehavior: Bound
import QtQuick
import "../core"

// Edge-to-edge glass keeps the existing bar geometry and compositor blur.
Rectangle {
    id: surface
    property bool editing: false
    // The material to draw (the chosen one, unless the wallpaper refuses "clear") and, for a
    // see-through bar over a wallpaper that is light and dark by turns, how opaque a scrim of
    // the theme's background covers it so the ink stays readable (core/BarInk.js).
    property string material: AppearanceSettings.barMaterial
    property real scrim: 0
    readonly property bool clearGlass: !DesktopStyle.kali && !DesktopStyle.bottom && material === "transparent"
    // Hide the entire material, including the edit tint and both edge lines.
    // Pointer handling and bar geometry belong to BarWindow, not this item.
    // The i3 bar paints its own plain black background.
    // The colour at the bar's lower edge, which the corners beside a full-screen window continue
    // (modules/bar/ScreenCorners.qml).
    readonly property color edgeColor: DesktopStyle.deepin ? Appearance.deepinBottom : clearGlass ? Theme.alpha(Theme.background, Math.max(scrim * .85, Appearance.light ? .14 : .12)) : Appearance.bar
    visible: !DesktopStyle.i3 && (DesktopStyle.kali || DesktopStyle.bottom || material !== "clear")
    implicitHeight: Appearance.barHeight
    gradient: Gradient {
        GradientStop {
            position: 0
            color: DesktopStyle.kali ? Appearance.bar : DesktopStyle.deepin ? Appearance.deepinTop : Theme.alpha(Theme.background, surface.clearGlass ? Math.max(surface.scrim, Appearance.light ? .24 : .22) : (Appearance.light ? .78 : .76))
            Behavior on color {
                ColorAnimation {
                    duration: 180
                }
            }
        }
        GradientStop {
            position: 1
            color: surface.edgeColor
            Behavior on color {
                ColorAnimation {
                    duration: 180
                }
            }
        }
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
        color: Theme.alpha(Theme.text, surface.clearGlass ? (Appearance.light ? .035 : .065) : (Appearance.light ? .06 : .10))
    }
    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: 1
        color: surface.editing ? Theme.alpha(Theme.accent, .8) : Theme.alpha(Appearance.divider, surface.clearGlass ? Appearance.divider.a * .45 : Appearance.divider.a)
        Behavior on color {
            ColorAnimation {
                duration: 150
            }
        }
    }
}
