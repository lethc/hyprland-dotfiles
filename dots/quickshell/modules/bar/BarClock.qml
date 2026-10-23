pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import "../../core"
import "../../widgets"

// The clock is the trailing item in the menu bar. Playback stays in settings.
BarTile {
    id: tile

    property bool compact: false

    signal calendarRequested(var item)

    Accessible.name: Language.t("Calendario: ") + label
    fill: "transparent"
    interactive: true
    label: clock.date.toLocaleString(Language.locale, compact ? "dd MMM  h:mm AP" : "ddd dd MMM  h:mm AP")
    outline: "transparent"
    padding: 4
    textSize: 12
    tooltipText: Language.t("Abrir calendario · ") + clock.date.toLocaleDateString(Language.locale, Language.tr("dddd d 'de' MMMM", "dddd d MMMM"))

    onClicked: calendarRequested(tile)

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }
}
