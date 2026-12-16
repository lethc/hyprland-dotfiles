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

    onClicked: calendarRequested(tile)
    onRightClicked: menuRequested(tile)

    SystemClock {
        id: clock

        precision: AppearanceSettings.clock.clockShowTime && AppearanceSettings.clock.clockShowSeconds ? SystemClock.Seconds : SystemClock.Minutes
    }
}
