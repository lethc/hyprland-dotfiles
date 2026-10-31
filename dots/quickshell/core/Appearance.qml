pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick

// Sequoia-inspired materials. Every color follows the current desktop palette;
// these are presentation tokens, not another theme or persistent preference.
QtObject {
    readonly property int barHeight: DesktopStyle.profile.barHeight
    readonly property int barControlHeight: DesktopStyle.profile.controlHeight
    readonly property int barControlSpacing: DesktopStyle.deepin ? 4 : 8
    readonly property int panelRadius: DesktopStyle.profile.panelRadius
    readonly property int controlRadius: DesktopStyle.profile.controlRadius
    readonly property bool light: Theme.mode === "light"
    readonly property color deepinGlass: Qt.tint(Theme.background, Theme.alpha(Theme.accent, light ? .14 : .08))
    readonly property color deepinTop: Theme.alpha(deepinGlass, DesktopStyle.profile.panelOpacity)
    readonly property color deepinBottom: Theme.alpha(Qt.tint(Theme.background, Theme.alpha(Theme.accent, light ? .22 : .12)), DesktopStyle.profile.panelOpacity)
    readonly property color bar: DesktopStyle.deepin ? deepinTop : Theme.alpha(Theme.background, DesktopStyle.bottom ? DesktopStyle.profile.panelOpacity : light ? 0.72 : 0.66)
    readonly property color panel: DesktopStyle.deepin ? deepinTop : Theme.alpha(Theme.background, DesktopStyle.bottom ? DesktopStyle.profile.panelOpacity : light ? 0.82 : 0.78)
    readonly property color notification: Theme.alpha(Theme.background, light ? 0.62 : 0.54)
    readonly property color dock: DesktopStyle.deepin ? deepinTop : Theme.alpha(Theme.background, DesktopStyle.bottom ? DesktopStyle.profile.panelOpacity : light ? 0.82 : 0.78)
    readonly property color card: Theme.alpha(Theme.surfaceAlt, light ? 0.62 : 0.58)
    readonly property color control: DesktopStyle.deepin ? Theme.alpha(Theme.background, light ? .42 : .30) : Theme.alpha(Theme.text, light ? 0.055 : 0.065)
    readonly property color hover: Theme.alpha(Theme.text, light ? 0.10 : 0.11)
    readonly property color pressed: Theme.alpha(Theme.text, light ? 0.16 : 0.17)
    readonly property color selection: Theme.alpha(Theme.accent, light ? 0.20 : 0.28)
    readonly property color hairline: Theme.alpha(Theme.text, light ? 0.16 : 0.18)
    readonly property color divider: Theme.alpha(Theme.text, light ? 0.10 : 0.11)
    readonly property color sheen: Theme.alpha(light ? Theme.background : Theme.text, light ? 0.45 : 0.055)
    // Override only highlighted context-menu rows in UOS. Callers supply their
    // existing material/ink so both other profiles keep their original style.
    function menuFill(highlighted, legacyFill) {
        return DesktopStyle.deepin && highlighted ? Theme.accent : legacyFill;
    }
    // Avoid Qt treating the on-prefixed property initializer as a handler.
    readonly property color menuAccentInk: Theme.colors.onAccent
    function menuInk(highlighted, legacyInk) {
        return DesktopStyle.deepin && highlighted ? menuAccentInk : legacyInk;
    }
}
