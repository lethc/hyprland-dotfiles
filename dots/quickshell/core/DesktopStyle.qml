pragma Singleton
pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick
import "DesktopStyles.js" as Styles

Scope {
    readonly property string styleName: AppearanceSettings.desktopStyle
    readonly property var profile: Styles.profile(styleName, definitions.profiles[styleName])
    readonly property bool bottom: profile.bottom
    readonly property bool deepin: styleName === "deepin"
    readonly property bool kali: styleName === "kali"
    readonly property bool i3: styleName === "i3"
    // The original top bar, the only one whose material the Settings choose (a fade or nothing).
    readonly property bool skyline: styleName === "current"
    // i3's colour roles, filled from the selected palette.
    readonly property var i3Colors: Styles.i3Palette(Theme)
    readonly property string monoFont: "DejaVu Sans Mono"
    function barY(height, barHeight) {return Styles.barY(height,barHeight,bottom);}
    function popupY(barHeight, popupHeight, gap=6) {return Styles.popupY(barHeight,popupHeight,bottom,gap);}
    FileView {
        path: Quickshell.shellPath("config/desktop-styles.json")
        watchChanges: true
        onFileChanged: reload()
        JsonAdapter {id:definitions;property var profiles: ({})}
    }
}
