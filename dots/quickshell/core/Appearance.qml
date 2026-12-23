pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick

// Shared semantic materials, derived from the active presentation and palette.
QtObject {
    readonly property int barHeight: DesktopStyle.profile.barHeight
    readonly property int barControlHeight: DesktopStyle.profile.controlHeight
    readonly property int barControlSpacing: DesktopStyle.deepin || DesktopStyle.kali ? 4 : 8
    readonly property int panelRadius: DesktopStyle.profile.panelRadius
    readonly property int controlRadius: DesktopStyle.profile.controlRadius
    readonly property bool light: Theme.mode === "light"
    // Overlay content tokens; the i3 style swaps in dmenu's stock look.
    readonly property var i3Menu: DesktopStyle.i3Colors.menu
    readonly property string uiFont: DesktopStyle.i3 ? DesktopStyle.monoFont : "Google Sans Flex"
    readonly property color uiText: DesktopStyle.i3 ? i3Menu.text : Theme.text
    readonly property color uiMuted: DesktopStyle.i3 ? i3Menu.muted : Theme.muted
    readonly property color uiAccent: DesktopStyle.i3 ? i3Menu.selectedText : Theme.accent
    readonly property color uiSelection: DesktopStyle.i3 ? i3Menu.selectedBackground : selection
    readonly property color uiHover: DesktopStyle.i3 ? i3Menu.hover : hover
    readonly property color uiControl: DesktopStyle.i3 ? i3Menu.background : control
    readonly property color uiDivider: DesktopStyle.i3 ? i3Menu.hover : divider
    readonly property color deepinGlass: Qt.tint(Theme.background, Theme.alpha(Theme.accent, light ? .14 : .08))
    readonly property color deepinTop: Theme.alpha(deepinGlass, DesktopStyle.profile.panelOpacity)
    readonly property color deepinBottom: Theme.alpha(Qt.tint(Theme.background, Theme.alpha(Theme.accent, light ? .22 : .12)), DesktopStyle.profile.panelOpacity)
    readonly property color bar: DesktopStyle.kali ? Theme.alpha(Theme.background, DesktopStyle.profile.panelOpacity) : DesktopStyle.deepin ? deepinTop : Theme.alpha(Theme.background, DesktopStyle.bottom ? DesktopStyle.profile.panelOpacity : light ? 0.72 : 0.66)
    // Skyline panels are glass: a tint thin enough to show the blurred wallpaper, thick enough that
    // the ink holds 4.5:1 over the worst two percent of even a very light one, and the muted ink
    // about 4:1 (simulated over light, mid and dark wallpapers; 0.60 left the muted ink at 3).
    // The other presentations keep their own.
    readonly property real panelTint: DesktopStyle.skyline ? (light ? 0.70 : 0.65) : DesktopStyle.bottom ? DesktopStyle.profile.panelOpacity : light ? 0.82 : 0.78
    readonly property color panel: DesktopStyle.kali ? Theme.alpha(Theme.background, DesktopStyle.profile.panelOpacity) : DesktopStyle.deepin ? deepinTop : Theme.alpha(Theme.background, panelTint)
    // The global menu's cascade is more see-through than a panel in Skyline, where the blur carries
    // it. Keep it above 0.5: the bar's layer rule (config/layer_rule.lua) stops blurring its popups below.
    readonly property color cascadePanel: DesktopStyle.bottom || DesktopStyle.kali ? panel : Theme.alpha(Theme.background, light ? 0.66 : 0.60)
    readonly property color notification: DesktopStyle.kali ? Theme.alpha(Theme.background,.97) : Theme.alpha(Theme.background, light ? 0.68 : 0.62)
    readonly property color dock: DesktopStyle.kali ? Theme.alpha(Theme.background, DesktopStyle.profile.panelOpacity) : DesktopStyle.deepin ? deepinTop : Theme.alpha(Theme.background, panelTint)
    readonly property color card: Theme.alpha(Theme.surfaceAlt, light ? 0.62 : 0.58)
    readonly property color control: DesktopStyle.kali ? Theme.surfaceAlt : DesktopStyle.deepin ? Theme.alpha(Theme.background, light ? .42 : .30) : Theme.alpha(Theme.text, light ? 0.055 : 0.065)
    readonly property color hover: Theme.alpha(Theme.text, light ? 0.10 : 0.11)
    // The theme of the Skyline bar: "glass", "islands" or "mix"; empty in the other styles.
    readonly property string barLook: DesktopStyle.skyline ? AppearanceSettings.barTheme : ""
    readonly property bool barIslands: barLook === "islands" || barLook === "mix"
    // Its glass, the same dark glass and hairline as the quick settings; hover goes on top.
    readonly property color barGlass: Theme.alpha(Theme.background, light ? 0.60 : 0.55)
    readonly property color barRim: Theme.alpha(Theme.text, 0.20)
    readonly property color barActive: Theme.alpha(Theme.accent, light ? 0.24 : 0.30)
    readonly property color barActiveRim: Theme.alpha(Theme.accent, 0.55)
    readonly property color pressed: Theme.alpha(Theme.text, light ? 0.16 : 0.17)
    readonly property color selection: DesktopStyle.i3 ? Theme.colors.selection : Theme.alpha(Theme.accent, light ? 0.20 : 0.28)
    readonly property color hairline: Theme.alpha(Theme.text, light ? 0.16 : 0.18)
    readonly property color divider: Theme.alpha(Theme.text, light ? 0.10 : 0.11)
    readonly property color sheen: Theme.alpha(light ? Theme.background : Theme.text, light ? 0.45 : 0.055)
    // Classic context-menu selection in UOS and Kali. Other presentations keep
    // the material and ink supplied by their callers.
    function menuFill(highlighted, legacyFill) {
        return (DesktopStyle.deepin || DesktopStyle.kali) && highlighted ? Theme.accent : legacyFill;
    }
    // Avoid Qt treating the on-prefixed property initializer as a handler.
    readonly property color menuAccentInk: Theme.colors.onAccent
    function menuInk(highlighted, legacyInk) {
        return (DesktopStyle.deepin || DesktopStyle.kali) && highlighted ? menuAccentInk : legacyInk;
    }
}
