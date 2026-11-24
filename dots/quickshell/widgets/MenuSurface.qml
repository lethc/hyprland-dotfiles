pragma ComponentBehavior: Bound
import QtQuick
import "../core"

// UOS glass and compact Kali menus; legacy profiles retain their material.
GlassSurface {
    property real legacyRadius: 12
    property real legacyEdgeStrength: 1
    property color legacyColor: Appearance.panel
    radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 6 : DesktopStyle.deepin ? 8 : legacyRadius)
    edgeStrength: DesktopStyle.kali ? .4 : DesktopStyle.deepin ? .6 : legacyEdgeStrength
    color: DesktopStyle.kali || DesktopStyle.deepin ? Appearance.panel : legacyColor
}
