pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "Annotations.js" as Draw

// The tools to draw on a screenshot, each with the letter that picks it.
BarPlate {
    id: bar
    property string tool: "select"
    property color colour: "red"
    property bool canUndo: false
    property bool canRedo: false
    // Which of its lists is open: a family of tools, "more" or "".
    property string open: ""
    property bool upwards: false
    property var extras: []
    property bool saves: false
    signal toolPicked(string tool)
    signal coloursRequested
    signal undoRequested
    signal redoRequested
    signal cancelled
    signal confirmed
    signal extraPicked(string id)
    // The last one used of each family is the one on its button.
    property var last: ({})
    onToolChanged: last = Object.assign({}, last, {[Draw.familyOf(tool)]: tool})

    readonly property var tools: ({
        select: {icon: "arrow_selector_tool", label: Language.tr("Elegir y mover", "Select and move"), key: "V"},
        rectangle: {icon: "rectangle", label: Language.tr("Rectángulo", "Rectangle"), key: "R"},
        "rectangle-filled": {icon: "rectangle", filled: true, label: Language.tr("Rectángulo relleno", "Filled rectangle"), key: "⇧R"},
        ellipse: {icon: "circle", label: Language.tr("Elipse", "Ellipse"), key: "E"},
        "ellipse-filled": {icon: "circle", filled: true, label: Language.tr("Elipse rellena", "Filled ellipse"), key: "⇧E"},
        arrow: {icon: "north_east", label: Language.tr("Flecha", "Arrow"), key: "A"},
        polyline: {icon: "polyline", label: Language.tr("Flecha de varios tramos", "Arrow with corners"), key: "⇧A"},
        curve: {icon: "line_curve", label: Language.tr("Flecha curva", "Curved arrow"), key: "C"},
        line: {icon: "pen_size_2", label: Language.tr("Línea", "Line"), key: "W"},
        double: {icon: "arrow_range", label: Language.tr("Flecha doble", "Double arrow"), key: "⇧W"},
        pencil: {icon: "stylus_note", label: Language.tr("Lápiz", "Pencil"), key: "D"},
        highlighter: {icon: "format_ink_highlighter", label: Language.tr("Resaltador", "Highlighter"), key: "H"},
        text: {icon: "title", label: Language.tr("Texto", "Text"), key: "T"},
        mosaic: {icon: "blur_on", label: Language.tr("Pixelar", "Pixelate"), key: "G"},
        badge: {icon: "counter_1", label: Language.tr("Número", "Number"), key: "B"}
    })

    ToolButton {
        icon: "palette"
        key: "Q"
        mark: bar.colour
        label: Language.tr("Color y grosor", "Colour and thickness")
        onClicked: bar.coloursRequested()
    }
    BarSeparator {}
    Repeater {
        model: Object.keys(Draw.FAMILIES)
        ToolButton {
            id: button
            required property string modelData
            readonly property string shown: bar.last[modelData] ?? modelData
            readonly property var about: bar.tools[shown]
            icon: about.icon
            key: bar.tools[modelData].key
            label: about.label
            family: Draw.FAMILIES[modelData].length > 1
            chosen: Draw.familyOf(bar.tool) === modelData
            onMore: if (family)
                bar.open = bar.open === modelData ? "" : modelData
            onClicked: {
                const was = chosen;
                bar.toolPicked(shown);
                // The first click picks it and shows the rest; one more hides them.
                bar.open = family && !(was && bar.open === modelData) ? modelData : "";
            }
            OptionList {
                visible: bar.open === button.modelData
                upwards: bar.upwards
                current: bar.tool
                options: Draw.FAMILIES[button.modelData].map(id => Object.assign({id: id}, bar.tools[id]))
                onPicked: id => {
                    bar.toolPicked(id);
                    bar.open = "";
                }
            }
        }
    }
    BarSeparator {}
    ToolButton {
        icon: "undo"
        key: "Z"
        label: Language.tr("Deshacer", "Undo")
        enabled: bar.canUndo
        onClicked: bar.undoRequested()
    }
    ToolButton {
        icon: "redo"
        key: "X"
        label: Language.tr("Rehacer", "Redo")
        enabled: bar.canRedo
        onClicked: bar.redoRequested()
    }
    ToolButton {
        id: more
        icon: "more_horiz"
        height: 42
        label: Language.tr("Más", "More")
        chosen: bar.open === "more"
        onClicked: bar.open = bar.open === "more" ? "" : "more"
        OptionList {
            visible: bar.open === "more"
            upwards: bar.upwards
            options: bar.extras
            x: more.width - width
            onPicked: id => {
                bar.open = "";
                bar.extraPicked(id);
            }
        }
    }
    BarSeparator {}
    ToolButton {
        icon: "close"
        height: 42
        label: Language.tr("Descartar", "Discard") + " (Esc)"
        onClicked: bar.cancelled()
    }
    ToolButton {
        icon: "check"
        height: 42
        label: (bar.saves ? Language.tr("Terminar, copiar y guardar", "Finish, copy and save") : Language.tr("Terminar y copiar", "Finish and copy")) + Language.tr(" (Intro)", " (Enter)")
        ink: Theme.onAccent
        color: Theme.accent
        onClicked: bar.confirmed()
    }
}
