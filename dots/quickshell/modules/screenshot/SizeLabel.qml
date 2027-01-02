pragma ComponentBehavior: Bound
import QtQuick
import "../../core"

// The size in pixels of a region, next to its corner.
Rectangle {
    id: label
    required property var box
    required property real ratio
    required property Item bounds
    readonly property real under: (box?.y ?? 0) + (box?.height ?? 0) + 8
    x: Math.max(8, Math.min(bounds.width - width - 8, (box?.x ?? 0) + (box?.width ?? 0) - width))
    y: under + height + 8 <= bounds.height ? under : under - height - 16
    width: size.implicitWidth + 14
    height: size.implicitHeight + 6
    radius: DesktopStyle.i3 ? 0 : 6
    color: Theme.alpha(Theme.background, .92)
    Text {
        id: size
        anchors.centerIn: parent
        text: Math.round((label.box?.width ?? 0) * label.ratio) + " × " + Math.round((label.box?.height ?? 0) * label.ratio)
        color: Theme.text
        font.family: Appearance.uiFont
        font.pixelSize: 12
        font.features: ({tnum: 1})
    }
}
