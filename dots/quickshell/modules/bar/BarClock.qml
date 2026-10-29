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
    signal menuRequested(var item)

    Accessible.name: Language.t("Calendario: ") + label
    fill: "transparent"
    interactive: true
    secondaryClick: true
    label: ClockFormat.format(clock.date, Language.locale, AppearanceSettings.clock)
    outline: "transparent"
    padding: 4
    textSize: 12
    tooltipText: Language.tr("Notificaciones y calendario · ", "Notifications and calendar · ") + clock.date.toLocaleDateString(Language.locale, Language.tr("dddd d 'de' MMMM", "dddd d MMMM"))

    onClicked: calendarRequested(tile)
    onRightClicked: menuRequested(tile)

    SystemClock {
        id: clock

        precision: AppearanceSettings.clock.clockShowTime && AppearanceSettings.clock.clockShowSeconds ? SystemClock.Seconds : SystemClock.Minutes
    }
}
