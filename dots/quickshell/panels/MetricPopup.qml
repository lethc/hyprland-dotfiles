pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Controls
import "../core"
import "../widgets"

// Frame shared by the CPU, RAM, disk and network popups: header, scrolling body
// and the `scripts/metric-details.py <kind>` probe. Each popup supplies only its
// own `sections` and reads its figures from `readings`.
AnimatedPopup {
    id: popup
    required property var barWindow
    required property var desktop
    // metric-details.py argument: cpu, ram, disk or network.
    required property string kind
    property string title: ""
    property string symbol: "monitoring"
    property string subtitle: ""
    property real positionX: 0
    property int refreshInterval: 2000
    // Height of a typical body, used until the real one is known.
    property int typicalHeight: 480
    property Component sections: null
    // Kept between opens so a reopened popup is complete at once.
    property var readings: ({})
    readonly property real headerHeight: 89
    readonly property real bodyHeight: body.item ? body.item.implicitHeight : 0
    readonly property int maximumHeight: barWindow.screen.height - 140

    function refresh() { if (!probe.running) probe.running = true; }

    anchor.rect.x: Math.max(8, Math.min(positionX, barWindow.width - implicitWidth - 8))
    anchor.rect.y: DesktopStyle.popupY(barWindow.height, implicitHeight, 8)
    anchor.window: barWindow
    color: "transparent"
    implicitHeight: Math.min(maximumHeight, Object.keys(readings).length ? headerHeight + bodyHeight + 14 : typicalHeight)
    implicitWidth: Math.min(380, barWindow.screen.width - 24)
    visible: false
    onVisibleChanged: if (visible) refresh()

    Process {
        id: probe
        command: ["python3", Paths.script("metric-details.py"), popup.kind]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const parsed = JSON.parse(text);
                    if (!parsed.error)
                        popup.readings = parsed;
                } catch (e) {
                    // Keep the previous readings; the next tick tries again.
                }
            }
        }
    }
    Timer { interval: popup.refreshInterval; repeat: true; running: popup.visible; onTriggered: popup.refresh() }

    GlassSurface {
        BarReveal { shown: popup.visible }
        anchors.fill: parent
        radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 6 : 20)
        focus: true
        Keys.onEscapePressed: popup.visible = false
        Text {
            id: glyph
            x: 20; y: 17; width: 24; height: 26
            text: popup.symbol
            verticalAlignment: Text.AlignVCenter
            color: Theme.accent
            font.family: "Material Symbols Rounded"; font.pixelSize: 22
        }
        Text {
            x: 52; y: 17; height: 26; width: parent.width - 52 - 58
            text: popup.title
            verticalAlignment: Text.AlignVCenter
            color: Theme.text
            font.family: Appearance.uiFont; font.pixelSize: 18; font.bold: true
            elide: Text.ElideRight
        }
        ChoiceChip {
            x: parent.width - 48; y: 16; width: 28; text: "×"
            onClicked: popup.visible = false
        }
        Text {
            x: 20; y: 52; width: parent.width - 40
            text: popup.subtitle
            visible: text !== ""
            color: Theme.muted
            font.family: Appearance.uiFont; font.pixelSize: 11
            textFormat: Text.PlainText; elide: Text.ElideRight
        }
        Rectangle { x: 20; y: 76; width: parent.width - 40; height: 1; color: Appearance.divider }
        Flickable {
            id: scrollArea
            x: 16; y: 89; width: parent.width - 32; height: parent.height - y - 14
            clip: true
            contentHeight: body.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {
                width: 4; policy: ScrollBar.AsNeeded
                contentItem: Rectangle { implicitWidth: 4; radius: DesktopStyle.i3 ? 0 : 2; color: Theme.muted; opacity: parent.active ? .45 : 0 }
                background: Item {}
            }
            Loader {
                id: body
                width: scrollArea.width - 8
                sourceComponent: popup.sections
            }
        }
    }
}
