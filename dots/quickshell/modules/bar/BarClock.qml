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

    Accessible.name: Language.t("Calendario: ") + label
    fill: "transparent"
    interactive: true
    secondaryClick: true
    label: DesktopStyle.deepin ? "" : ClockFormat.format(clock.date, Language.locale, AppearanceSettings.clock)
    implicitWidth:DesktopStyle.deepin ? Math.max(74,uosClock.implicitWidth+8) : labelContentWidth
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
