pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import "../../core"
import "../../widgets"
import "../../core/ClockFormat.js" as ClockFormat

// The clock is the trailing item in the menu bar. Playback stays in settings.
BarTile {
    id: tile

    property bool compact: false

    signal calendarRequested(var item)
    signal notificationsRequested(var item)
    // The pointer came in over the half of that tab.
    signal pointed(string tab)

    // Not a binding: `hovered` changes before the position's own signal, so one would still
    // hold the half the pointer left.
    function pointedTab() {
        return pointerX < width / 2 ? "notifications" : "calendar";
    }
    signal menuRequested(var item)

    Accessible.name: Language.t("Calendario: ") + written
    fill: "transparent"
    interactive: true
    secondaryClick: true
    readonly property string written: ClockFormat.format(clock.date, Language.locale, AppearanceSettings.clock)
    label: DesktopStyle.deepin || tiled ? "" : written
    implicitWidth:DesktopStyle.deepin ? Math.max(74,uosClock.implicitWidth+8) : tiled ? dayAndTime.implicitWidth + 8 : labelContentWidth
    tiled: DesktopStyle.skyline
    bare: true
    // Skyline: no dot between them, the time is in bold.
    Row {
        id: dayAndTime
        anchors.centerIn: parent
        height: parent.height
        spacing: 7
        visible: tile.tiled
        Repeater {
            model: tile.tiled ? ClockFormat.pieces(clock.date, Language.locale, AppearanceSettings.clock) : []
            Text {
                required property var modelData
                height: dayAndTime.height
                verticalAlignment: Text.AlignVCenter
                renderType: Text.CurveRendering
                text: modelData.text
                color: Theme.text
                font.family: Appearance.uiFont
                font.pixelSize: 12
                font.bold: modelData.time
            }
        }
    }
    Column {
        id:uosClock;visible:DesktopStyle.deepin;anchors.centerIn:parent;spacing:0
        Repeater {
            model:ClockFormat.deepinLines(clock.date,Language.locale,AppearanceSettings.snapshot)
            Text{renderType:Text.CurveRendering;required property string modelData;required property int index;text:modelData;color:index===0?Theme.text:Theme.muted;font.family:Appearance.uiFont;font.pixelSize:index===0?12:9}
        }
    }
    outline: "transparent"
    padding: 4
    textSize: 12
    tooltipText: Language.tr("Notificaciones y calendario · ", "Notifications and calendar · ") + clock.date.toLocaleDateString(Language.locale, Language.tr("dddd d 'de' MMMM", "dddd d MMMM"))

    // One button to the eye, two to the pointer: notifications at the left half, calendar at the right.
    onClicked: {
        if (pointedTab() === "notifications")
            notificationsRequested(tile);
        else
            calendarRequested(tile);
    }
    onRightClicked: menuRequested(tile)
    onHoveredChanged: if (hovered) pointed(pointedTab())

    SystemClock {
        id: clock

        precision: AppearanceSettings.clock.clockShowTime && AppearanceSettings.clock.clockShowSeconds ? SystemClock.Seconds : SystemClock.Minutes
    }
}
