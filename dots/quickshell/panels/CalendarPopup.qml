pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Hyprland
import QtQuick
import "../core"
import "../widgets"

PopupWindow {
    id: cal

    required property var barWindow
    readonly property real contentWidth: implicitWidth - 28
    readonly property color gold: Theme.accent
    readonly property color ink: Theme.text
    property real positionX: 0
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

    anchor.rect.x: Math.max(8, Math.min(positionX, barWindow.width - implicitWidth - 8))
    anchor.rect.y: barWindow.height + 6
    anchor.window: barWindow
    color: "transparent"
    grabFocus: true
    implicitHeight: 386
    implicitWidth: 336
    visible: false

    SystemClock {
        id: today

        precision: SystemClock.Minutes
    }
    GlassSurface {
        anchors.fill: parent
        radius: 11

        Column {
            spacing: 10
            width: cal.contentWidth
            x: 14
            y: 12

            Row {
                spacing: 6
                width: parent.width

                Label {
                    font.weight: Font.DemiBold
                    height: 24
                    text: "Calendario"
                    verticalAlignment: Text.AlignVCenter
                    width: parent.width - 82
                }
                DesktopButton {
                    implicitWidth: 46
                    text: Language.t("Hoy")

                    onClicked: cal.selected = new Date()
                }
                DesktopButton {
                    flat: true
                    implicitWidth: 24
                    text: "×"

                    onClicked: cal.visible = false
                }
            }
            Rectangle {
                color: Appearance.control
                height: 25
                radius: 5
                width: parent.width

                Row {
                    anchors.fill: parent
                    anchors.margins: 2

                    Repeater {
                        model: ["Year", "Month", "Week", "Day"]

                        Rectangle {
                            id: segment

                            required property string modelData

                            border.color: Appearance.hairline
                            border.width: cal.view === modelData ? 1 : 0
                            color: cal.view === modelData ? Appearance.panel : segmentHover.containsMouse ? Appearance.hover : "transparent"
                            height: 21
                            radius: 4
                            width: (cal.contentWidth - 4) / 4

                            Label {
                                anchors.centerIn: parent
                                font.pixelSize: 11
                                font.weight: cal.view === segment.modelData ? Font.DemiBold : Font.Normal
                                text: cal.viewName(segment.modelData)
                            }
                            MouseArea {
                                id: segmentHover

                                anchors.fill: parent
                                hoverEnabled: true

                                onClicked: cal.view = segment.modelData
                            }
                        }
                    }
                }
            }
            Row {
                spacing: 4
                width: parent.width

                DesktopButton {
                    flat: true
                    implicitWidth: 24
                    text: "‹"

                    onClicked: cal.shift(-1)
                }
                Label {
                    elide: Text.ElideRight
                    font.weight: Font.DemiBold
                    height: 24
                    horizontalAlignment: Text.AlignHCenter
                    text: cal.view === "Year" ? String(cal.selected.getFullYear()) : cal.view === "Month" ? cal.selected.toLocaleDateString(cal.interfaceLocale, "MMMM yyyy") : cal.view === "Week" ? Language.t("Semana del ") + cal.weekStart(cal.selected).toLocaleDateString(cal.interfaceLocale, "dd MMM") : cal.selected.toLocaleDateString(cal.interfaceLocale, "dd MMM yyyy")
                    verticalAlignment: Text.AlignVCenter
                    width: parent.width - 56
                }
                DesktopButton {
                    flat: true
                    implicitWidth: 24
                    text: "›"

                    onClicked: cal.shift(1)
                }
            }
            Item {
                height: 226
                width: parent.width

                Flickable {
                    anchors.fill: parent
                    boundsBehavior: Flickable.StopAtBounds
                    clip: true
                    contentHeight: months.height
                    visible: cal.view === "Year"

                    Grid {
                        id: months

                        columnSpacing: 12
                        columns: 2
                        rowSpacing: 12

                        Repeater {
                            model: 12

                            Column {
                                required property int index

                                spacing: 4
                                width: (cal.contentWidth - 12) / 2

                                Label {
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                    text: cal.dateAt(cal.selected.getFullYear(), parent.index, 1).toLocaleDateString(cal.interfaceLocale, "MMMM")
                                }
                                MonthGrid {
                                    cell: parent.width / 7
                                    compact: true
                                    month: parent.index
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
                                    color: cal.same(weekDay.date, cal.selected) ? Theme.accent : weekHover.containsMouse ? Appearance.hover : "transparent"
                                    height: 28
                                    radius: 14
                                    width: 28
                                    y: 25

                                    Label {
                                        anchors.centerIn: parent
                                        color: cal.same(weekDay.date, cal.selected) ? Theme.onAccent : Theme.text
                                        text: weekDay.date.getDate()
                                    }
                                }
                                MouseArea {
                                    id: weekHover

                                    anchors.fill: parent
                                    hoverEnabled: true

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
                        font.pixelSize: 56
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
        font.family: "Google Sans Flex"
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
                model: ["L", "M", "X", "J", "V", "S", "D"]

                Label {
                    required property string modelData

                    color: Theme.muted
                    font.pixelSize: grid.compact ? 9 : 10
                    height: grid.compact ? 14 : 20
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

                    height: grid.compact ? 18 : 31
                    width: grid.cell

                    Rectangle {
                        anchors.centerIn: parent
                        color: day.selected ? Theme.accent : hover.containsMouse ? Appearance.hover : "transparent"
                        height: width
                        radius: width / 2
                        width: grid.compact ? 16 : 26

                        Label {
                            anchors.centerIn: parent
                            color: day.selected ? Theme.onAccent : !day.current ? Theme.alpha(Theme.text, 0.35) : cal.same(day.date, today.date) ? Theme.accent : Theme.text
                            font.pixelSize: grid.compact ? 9 : 12
                            font.weight: cal.same(day.date, today.date) ? Font.DemiBold : Font.Normal
                            text: day.date.getDate()
                        }
                    }
                    MouseArea {
                        id: hover

                        anchors.fill: parent
                        hoverEnabled: true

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
