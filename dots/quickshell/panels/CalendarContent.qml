pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import QtQuick.Controls
import "../core"
import "../widgets"

Item {
    id: cal
    property bool compact: false
    property bool showClose: true
    readonly property int inset: compact ? 16 : 20
    readonly property real contentWidth: width - inset * 2
    implicitWidth: 376
    implicitHeight: compact ? 356 : 452
    signal closeRequested
    property date selected: new Date()
    readonly property var interfaceLocale: Language.locale
    property string view: "Month"

    function dateAt(y, m, d) {
        return new Date(y, m, d, 12);
    }
    function same(a, b) {
        return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate();
    }
    function shift(n) {
        let y = selected.getFullYear(), m = selected.getMonth(), d = selected.getDate();
        if (view === "Year")
            y += n;
        else if (view === "Month")
            m += n;
        else
            d += n * (view === "Week" ? 7 : 1);
        if (view === "Month" || view === "Year")
            d = Math.min(d, dateAt(y, m + 1, 0).getDate());
        selected = dateAt(y, m, d);
    }
    function viewName(value) {
        return ({
                Year: Language.t("Año"),
                Month: Language.t("Mes"),
                Week: Language.t("Semana"),
                Day: Language.t("Día")
            })[value] || value;
    }
    function weekStart(d) {
        return dateAt(d.getFullYear(), d.getMonth(), d.getDate() - (d.getDay() + 6) % 7);
    }

    SystemClock {
        id: today

        precision: SystemClock.Minutes
    }
    GlassSurface {
        anchors.fill: parent
        radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 6 : 20)
        border.width: 0
        focus: true
        Keys.onEscapePressed: cal.closeRequested()

        Column {
            spacing: cal.compact ? 8 : 14
            width: cal.contentWidth
            x: cal.inset
            y: cal.inset

            Row {
                spacing: 6
                width: parent.width
                height: cal.compact ? 28 : 32
                Label {
                    font.bold: true
                    font.pixelSize: cal.compact ? 16 : 18
                    height: cal.compact ? 28 : 32
                    text: Language.t("Calendario")
                    verticalAlignment: Text.AlignVCenter
                    width: parent.width - (cal.showClose ? 88 : 54)
                }
                ChoiceChip {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 48
                    text: Language.t("Hoy")
                    onClicked: cal.selected = new Date()
                }
                ChoiceChip {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 28
                    visible: cal.showClose
                    text: "×"
                    onClicked: cal.closeRequested()
                }
            }
            Row {
                width: parent.width
                height: 28
                spacing: 6
                Repeater {
                    model: ["Year", "Month", "Week", "Day"]
                    ChoiceChip {
                        required property string modelData
                        width: (cal.contentWidth - 18) / 4
                        text: cal.viewName(modelData)
                        chosen: cal.view === modelData
                        onClicked: cal.view = modelData
                    }
                }
            }
            Row {
                spacing: 8
                width: parent.width
                height: 28

                ChoiceChip {
                    width: 28
                    text: "‹"

                    onClicked: cal.shift(-1)
                }
                Label {
                    elide: Text.ElideRight
                    font.weight: Font.DemiBold
                    height: 28
                    horizontalAlignment: Text.AlignHCenter
                    text: cal.view === "Year" ? String(cal.selected.getFullYear()) : cal.view === "Month" ? cal.selected.toLocaleDateString(cal.interfaceLocale, "MMMM yyyy") : cal.view === "Week" ? Language.t("Semana del ") + cal.weekStart(cal.selected).toLocaleDateString(cal.interfaceLocale, "dd MMM") : cal.selected.toLocaleDateString(cal.interfaceLocale, "dd MMM yyyy")
                    verticalAlignment: Text.AlignVCenter
                    width: parent.width - 72
                }
                ChoiceChip {
                    width: 28
                    text: "›"

                    onClicked: cal.shift(1)
                }
            }
            Item {
                height: cal.compact ? 190 : 240
                width: parent.width

                Flickable {
                    anchors.fill: parent
                    boundsBehavior: Flickable.StopAtBounds
                    clip: true
                    contentHeight: months.height
                    visible: cal.view === "Year"
                    ScrollBar.vertical: ScrollBar {
                        width: 4
                        policy: ScrollBar.AsNeeded
                        contentItem: Rectangle { implicitWidth: 4; radius: DesktopStyle.i3 ? 0 : 2; color: Theme.muted; opacity: parent.active ? 0.45 : 0 }
                        background: Item {}
                    }

                    Grid {
                        id: months

                        columnSpacing: 12
                        columns: 2
                        rowSpacing: 12

                        Repeater {
                            model: 12

                            Rectangle {
                                id: monthCard
                                required property int index
                                width: (cal.contentWidth - 12) / 2
                                height: miniMonth.height + 46
                                radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 4 : 12)
                                color: Appearance.control
                                Label {
                                    x: 10; y: 10
                                    font.pixelSize: 11
                                    font.bold: true
                                    text: cal.dateAt(cal.selected.getFullYear(), monthCard.index, 1).toLocaleDateString(cal.interfaceLocale, "MMMM")
                                }
                                MonthGrid {
                                    id: miniMonth
                                    x: 6; y: 34
                                    cell: (monthCard.width - 12) / 7
                                    compact: true
                                    month: monthCard.index
                                }
                            }
                        }
                    }
                }
                MonthGrid {
                    cell: cal.contentWidth / 7
                    visible: cal.view === "Month"
                }
                Column {
                    spacing: 16
                    visible: cal.view === "Week"
                    width: parent.width

                    Row {
                        Repeater {
                            model: 7

                            Item {
                                id: weekDay

                                readonly property date date: cal.dateAt(cal.weekStart(cal.selected).getFullYear(), cal.weekStart(cal.selected).getMonth(), cal.weekStart(cal.selected).getDate() + index)
                                required property int index

                                height: 80
                                width: cal.contentWidth / 7

                                Label {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    color: Theme.muted
                                    font.pixelSize: 10
                                    text: weekDay.date.toLocaleDateString(cal.interfaceLocale, "ddd")
                                }
                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    color: cal.same(weekDay.date, cal.selected) ? (DesktopStyle.kali ? Theme.accent : Appearance.selection) : weekHover.containsMouse ? Appearance.hover : Appearance.control
                                    height: 34
                                    radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 4 : 11)
                                    width: 34
                                    y: 25

                                    Label {
                                        anchors.centerIn: parent
                                        color: cal.same(weekDay.date, cal.selected) ? (DesktopStyle.kali ? Appearance.menuAccentInk : Theme.accent) : Theme.text
                                        text: weekDay.date.getDate()
                                    }
                                }
                                MouseArea {
                                    id: weekHover

                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor

                                    onClicked: {
                                        cal.selected = weekDay.date;
                                        cal.view = "Day";
                                    }
                                }
                            }
                        }
                    }
                    Label {
                        color: Theme.muted
                        font.pixelSize: 11
                        text: Language.t("Selecciona un día para abrirlo.")
                    }
                }
                Column {
                    anchors.centerIn: parent
                    spacing: 8
                    visible: cal.view === "Day"

                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        color: Theme.muted
                        text: cal.selected.toLocaleDateString(cal.interfaceLocale, "dddd")
                    }
                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        font.pixelSize: cal.compact ? 48 : 64
                        font.bold: true
                        text: cal.selected.getDate()
                    }
                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: cal.selected.toLocaleDateString(cal.interfaceLocale, "MMMM yyyy")
                    }
                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        color: Theme.accent
                        font.pixelSize: 11
                        text: cal.same(cal.selected, today.date) ? Language.t("Hoy") : ""
                    }
                }
            }
            Rectangle {
                color: Appearance.divider
                height: 1
                width: parent.width
            }
            Label {
                color: Theme.muted
                font.pixelSize: 10
                text: cal.view === "Year" ? Language.t("Desplázate para ver todos los meses") : Language.t("Sin calendarios conectados")
            }
        }
    }

    component Label: Text {
        color: Theme.text
        font.family: Appearance.uiFont
        font.pixelSize: 12
    }
    component MonthGrid: Column {
        id: grid

        property real cell: cal.contentWidth / 7
        property bool compact: false
        property int month: cal.selected.getMonth()
        property int year: cal.selected.getFullYear()

        spacing: 2

        Row {
            Repeater {
                model: Language.english ? ["M", "T", "W", "T", "F", "S", "S"] : ["L", "M", "X", "J", "V", "S", "D"]

                Label {
                    required property string modelData

                    color: Theme.muted
                    font.pixelSize: grid.compact ? 9 : 10
                    height: grid.compact ? 14 : cal.compact ? 18 : 20
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData
                    width: grid.cell
                }
            }
        }
        Grid {
            columns: 7

            Repeater {
                model: 42

                Item {
                    id: day

                    readonly property bool current: date.getMonth() === grid.month
                    readonly property date date: cal.dateAt(grid.year, grid.month, 1 - (cal.dateAt(grid.year, grid.month, 1).getDay() + 6) % 7 + index)
                    required property int index
                    readonly property bool selected: current && cal.same(date, cal.selected)

                    height: grid.compact ? 18 : cal.compact ? 26 : 34
                    width: grid.cell

                    Rectangle {
                        anchors.centerIn: parent
                        color: day.selected ? (DesktopStyle.kali ? Theme.accent : Appearance.selection) : hover.containsMouse ? Appearance.hover : "transparent"
                        height: width
                        radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 3 : grid.compact ? 5 : 10)
                        width: grid.compact ? 18 : cal.compact ? 25 : 32

                        Label {
                            anchors.centerIn: parent
                            color: day.selected ? (DesktopStyle.kali ? Appearance.menuAccentInk : Theme.accent) : !day.current ? Theme.alpha(Theme.text, 0.35) : cal.same(day.date, today.date) ? Theme.accent : Theme.text
                            font.pixelSize: grid.compact ? 9 : 12
                            font.weight: day.selected || cal.same(day.date, today.date) ? Font.DemiBold : Font.Normal
                            text: day.date.getDate()
                        }
                    }
                    MouseArea {
                        id: hover

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor

                        onClicked: {
                            cal.selected = day.date;
                            if (grid.compact)
                                cal.view = "Month";
                        }
                        onDoubleClicked: {
                            cal.selected = day.date;
                            cal.view = "Day";
                        }
                    }
                }
            }
        }
    }
}
