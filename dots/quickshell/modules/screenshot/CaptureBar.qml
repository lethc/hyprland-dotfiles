pragma ComponentBehavior: Bound
import QtQuick
import "../../core"

// What to capture, what goes behind a window and whether a file is kept.
BarPlate {
    id: bar
    required property var capture
    property bool closable: false
    property bool upwards: true
    // What the editor has open, or "" while it is chosen.
    property string kind: ""
    signal screenRequested
    signal modeRequested(string mode)
    signal cancelled
    readonly property alias menuOpen: backgrounds.visible
    function closeMenu() {
        backgrounds.visible = false;
    }
    readonly property var names: ({
        system: Language.tr("Seguir el sistema", "Follow the system"),
        white: Language.tr("Blanco", "White"),
        black: Language.tr("Negro", "Black"),
        real: Language.tr("Fondo real", "Real background"),
        transparent: Language.tr("Transparente", "Transparent")
    })

    ToolButton {
        icon: "desktop_windows"
        label: Language.tr("Toda la pantalla", "Whole screen") + " (F)"
        chosen: bar.kind === "screen"
        onClicked: bar.screenRequested()
    }
    Repeater {
        model: [
            {mode: "region", icon: "screenshot_region", label: Language.tr("Región: arrastra, o pulsa una ventana", "Region: drag, or click a window") + " (R)"},
            {mode: "window", icon: "select_window", label: Language.tr("Ventana: pulsa una; la rueda elige las de debajo", "Window: click one; the wheel picks those below") + " (W)"},
            {mode: "scroll", icon: "swipe_vertical", label: Language.tr("Con desplazamiento: elige una ventana o una parte de ella", "Scrolling: choose a window or a part of it") + " (D)"}
        ]
        ToolButton {
            required property var modelData
            // A scroll is made from the choice, and ends in the editor.
            visible: !bar.kind || modelData.mode !== "scroll"
            icon: modelData.icon
            label: modelData.label
            chosen: bar.kind ? bar.kind === modelData.mode : bar.capture.mode === modelData.mode
            onClicked: {
                bar.capture.mode = modelData.mode;
                bar.modeRequested(modelData.mode);
            }
        }
    }
    BarSeparator {}
    Rectangle {
        id: chooser
        anchors.verticalCenter: parent.verticalCenter
        width: chooserLabel.implicitWidth + 40
        height: 30
        radius: DesktopStyle.i3 ? 0 : 8
        color: chooserArea.pressed ? Appearance.pressed : chooserArea.containsMouse || bar.menuOpen ? Appearance.uiHover : Appearance.control
        Accessible.role: Accessible.ComboBox
        Accessible.name: chooserLabel.text
        Text {
            id: chooserLabel
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            text: Language.tr("Fondo: ", "Background: ") + bar.names[bar.capture.options.background]
            color: Appearance.uiText
            font.family: Appearance.uiFont
            font.pixelSize: 12
        }
        Text {
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            text: "keyboard_arrow_down"
            rotation: bar.menuOpen ? 180 : 0
            color: Appearance.uiMuted
            font.family: "Material Symbols Rounded"
            font.pixelSize: 16
        }
        MouseArea {
            id: chooserArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: backgrounds.visible = !backgrounds.visible
        }
        OptionList {
            id: backgrounds
            visible: false
            upwards: bar.upwards
            options: Object.keys(bar.names).map(id => ({id: id, label: bar.names[id]}))
            current: bar.capture.options.background
            onPicked: id => {
                visible = false;
                bar.capture.setOption("background", id);
            }
        }
    }
    ToolButton {
        anchors.verticalCenter: parent.verticalCenter
        icon: bar.capture.saves ? "folder_check" : "folder_off"
        label: bar.capture.saves ? Language.tr("Esta captura se copia y se guarda; pulsa para solo copiarla", "This one is copied and saved; click to only copy it") : Language.tr("Esta captura solo se copia; pulsa para guardarla también", "This one is only copied; click to save it too")
        chosen: bar.capture.saves
        onClicked: bar.capture.saves = !bar.capture.saves
    }
    BarSeparator {
        visible: bar.closable
    }
    ToolButton {
        visible: bar.closable
        icon: "close"
        label: Language.tr("Cancelar", "Cancel") + " (Esc)"
        onClicked: bar.cancelled()
    }
}
