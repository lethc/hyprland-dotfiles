pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../core"

Item {
    id: calendar
    property date today: new Date()
    property date month: today
    property date selected: today
    signal fullViewRequested
    readonly property int firstDay: (new Date(month.getFullYear(), month.getMonth(), 1).getDay() + 6) % 7
    function shift(step) {
        month = new Date(month.getFullYear(), month.getMonth() + step, 1);
    }
    Text {
        x: 20
        y: 30
        text: calendar.selected.getDate()
        color: Theme.text
        font.family: Appearance.uiFont
        font.pixelSize: 78
        font.weight: Font.Light
    }
    Text {
        x: 118
        y: 94
        text: "/ " + calendar.selected.toLocaleDateString(Language.locale, "MMM")
        color: Theme.text
        font.family: Appearance.uiFont
        font.pixelSize: 18
    }
    Text {
        x: 22
        y: 170
        text: calendar.selected.toLocaleDateString(Language.locale, "dddd\ndd/MM/yyyy")
        color: Theme.text
        font.family: Appearance.uiFont
        font.pixelSize: 14
        lineHeight: 1.4
    }
    DesktopButton {
        x: 20
        y: parent.height - 50
        text: Language.tr("Notificaciones y calendario", "Notifications and calendar")
        width: 180
        height: 32
        onClicked: calendar.fullViewRequested()
    }
    Item {
        id: gridArea
        x: 220
        y: 14
        width: parent.width - x - 14
        height: parent.height - 24
        Text {
            x: 0
            y: 8
            width: parent.width - 70
            text: calendar.month.toLocaleDateString(Language.locale, "MMMM yyyy")
            color: Theme.text
            font.family: Appearance.uiFont
            font.pixelSize: 13
            horizontalAlignment: Text.AlignHCenter
        }
        DesktopButton {
            x: parent.width - 64
            y: 0
            width: 28
            height: 28
            text: "‹"
            flat: true
            onClicked: calendar.shift(-1)
        }
        DesktopButton {
            x: parent.width - 32
            y: 0
            width: 28
            height: 28
            text: "›"
            flat: true
            onClicked: calendar.shift(1)
        }
        Grid {
            x: 0
            y: 40
            width: parent.width
            columns: 7
            columnSpacing: 0
            rowSpacing: 2
            Repeater {
                model: 7
                Text {
                    required property int index
                    width: gridArea.width / 7
                    height: 24
                    text: Language.locale.dayName(index + 1, Locale.ShortFormat).slice(0, 2)
                    horizontalAlignment: Text.AlignHCenter
                    color: Theme.muted
                    font.family: Appearance.uiFont
                    font.pixelSize: 11
                }
            }
            Repeater {
                model: 42
                Rectangle {
                    id: day
                    required property int index
                    readonly property date date: new Date(calendar.month.getFullYear(), calendar.month.getMonth(), index - calendar.firstDay + 1)
                    readonly property bool current: date.getMonth() === calendar.month.getMonth()
                    readonly property bool chosen: date.toDateString() === calendar.selected.toDateString()
                    width: gridArea.width / 7
                    height: 29
                    radius: DesktopStyle.i3 ? 0 : 6
                    color: chosen ? Theme.accent : mouse.containsMouse ? Appearance.hover : "transparent"
                    Text {
                        anchors.centerIn: parent
                        text: day.date.getDate()
                        color: day.chosen ? Theme.onAccent : day.current ? Theme.text : Theme.alpha(Theme.text, .38)
                        font.family: Appearance.uiFont
                        font.pixelSize: 12
                    }
                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: calendar.selected = day.date
                    }
                }
            }
        }
    }
}
