pragma ComponentBehavior: Bound
import QtQuick
import "../core"

// Context menus share UOS glass; other desktop profiles retain their material.
GlassSurface {
    property real legacyRadius: 12
    property real legacyEdgeStrength: 1
    property color legacyColor: Appearance.panel
    radius: DesktopStyle.deepin ? 8 : legacyRadius
    edgeStrength: DesktopStyle.deepin ? .6 : legacyEdgeStrength
    color: DesktopStyle.deepin ? Appearance.panel : legacyColor
}
