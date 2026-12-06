pragma ComponentBehavior: Bound
import QtQuick
import "../core"
import "../core/MetricFormat.js" as Format

// A thin usage bar. The fill turns orange and red as the resource runs out.
Rectangle {
    id: bar
    property real progress: 0
    property int thickness: 3
    readonly property color ink: ({normal: Theme.accent, warning: Theme.orange, critical: Theme.red})[Format.level(progress)]
    width: 100; height: visible ? thickness : 0
    radius: DesktopStyle.i3 ? 0 : thickness / 2
    color: Appearance.hover
    Rectangle {
        width: parent.width * Math.max(0, Math.min(1, bar.progress))
        height: parent.height; radius: parent.radius; color: bar.ink
        Behavior on width { NumberAnimation { duration: 180 } }
    }
}
