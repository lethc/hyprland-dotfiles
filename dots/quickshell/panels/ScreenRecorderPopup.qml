pragma ComponentBehavior: Bound
import QtQuick
import "../core"
import "../widgets"

// The bar's screen recorder: what to record before it starts; the time, pause and stop during it.
AnimatedPopup {
    id: popup
    required property var barWindow
    // Shared ScreenRecorderState.
    required property var recorder
    property real positionX: 0
    readonly property var options: recorder.options

    function begin() {
        visible = false;
        recorder.start(barWindow.screen.name);
    }

    onVisibleChanged: if (visible) recorder.check()
    anchor.rect.x: Math.max(8, Math.min(positionX, barWindow.width - implicitWidth - 8))
    anchor.rect.y: DesktopStyle.popupY(barWindow.height, implicitHeight, 8)
    anchor.window: barWindow
    color: "transparent"
    implicitHeight: content.y + content.implicitHeight + 16
    implicitWidth: Math.min(320, barWindow.screen.width - 24)

    GlassSurface {
        BarReveal { shown: popup.visible }
        anchors.fill: parent
        border.width: 0
        radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 6 : 20)
        focus: true
        Keys.onEscapePressed: popup.visible = false
        Text {
            x: 20; y: 17; width: parent.width - 76
            text: popup.recorder.paused ? Language.tr("Grabación en pausa", "Recording paused")
                : popup.recorder.active ? Language.tr("Grabando la pantalla", "Recording the screen") : Language.tr("Grabar pantalla", "Record the screen")
            color: Theme.text
            font.family: Appearance.uiFont; font.pixelSize: 18; font.bold: true
            elide: Text.ElideRight
        }
        ChoiceChip {
            x: parent.width - 48; y: 13; width: 28; text: "×"
            Accessible.name: Language.tr("Cerrar", "Close")
            onClicked: popup.visible = false
        }
        Column {
            id: content
            x: 16; y: 54; width: parent.width - 32
            spacing: 8

            Row {
                visible: !popup.recorder.active
                width: parent.width
                spacing: 8
                Repeater {
                    model: [{area: false, label: Language.tr("Esta pantalla", "This screen")}, {area: true, label: Language.tr("Área o ventana", "Area or window")}]
                    ChoiceChip {
                        required property var modelData
                        width: (content.width - 8) / 2
                        text: modelData.label
                        chosen: popup.options.area === modelData.area
                        onClicked: popup.recorder.setOption("area", modelData.area)
                    }
                }
            }
            Repeater {
                model: popup.recorder.active ? [] : [{name: "sound", symbol: "volume_up", label: Language.tr("Sonido del equipo", "Computer sound")},
                    {name: "microphone", symbol: "mic", label: Language.tr("Micrófono", "Microphone")},
                    {name: "cursor", symbol: "arrow_selector_tool", label: Language.tr("Mostrar el puntero", "Show the pointer")},
                    {name: "clicks", symbol: "mouse", label: Language.tr("Mostrar los clics", "Show the clicks")},
                    {name: "keys", symbol: "keyboard", label: Language.tr("Mostrar las teclas", "Show the keys")}]
                SwitchRow {
                    required property var modelData
                    objectName: "recorder-" + modelData.name
                    symbol: modelData.symbol
                    label: modelData.label
                    on: popup.options[modelData.name] === true
                    onFlipped: popup.recorder.setOption(modelData.name, !on)
                }
            }
            Text {
                visible: !popup.recorder.active && popup.options.keys === true
                width: parent.width
                leftPadding: 6; rightPadding: 6
                text: Language.tr("El vídeo mostrará lo que escribas. Se ocultan las contraseñas de la terminal, del bloqueo y del sistema, pero no las que escribas en páginas web.",
                    "The video will show what you type. Passwords of the terminal, the lock screen and the system are hidden, but not those typed in web pages.")
                color: Theme.orange
                font.family: Appearance.uiFont; font.pixelSize: 11
                wrapMode: Text.Wrap
            }
            DesktopButton {
                objectName: "recorder-start"
                visible: !popup.recorder.active
                width: parent.width; height: 32
                primary: true
                text: popup.options.area ? Language.tr("Elegir área y grabar", "Choose the area and record") : Language.tr("Empezar a grabar", "Start recording")
                onClicked: popup.begin()
            }

            Text {
                visible: popup.recorder.running
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: popup.recorder.time
                color: popup.recorder.paused ? Theme.muted : Theme.red
                font.family: Appearance.uiFont; font.pixelSize: 34; font.bold: true
            }
            Text {
                visible: popup.recorder.active
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: popup.recorder.summary
                color: Theme.muted
                font.family: Appearance.uiFont; font.pixelSize: 12
                wrapMode: Text.Wrap
            }
            Row {
                visible: popup.recorder.running
                width: parent.width
                spacing: 8
                DesktopButton {
                    objectName: "recorder-pause"
                    width: (parent.width - 8) / 2; height: 32
                    text: popup.recorder.paused ? Language.tr("Reanudar", "Resume") : Language.tr("Pausar", "Pause")
                    onClicked: popup.recorder.pause()
                }
                DesktopButton {
                    objectName: "recorder-stop"
                    width: (parent.width - 8) / 2; height: 32
                    primary: true
                    text: Language.tr("Detener y guardar", "Stop and save")
                    onClicked: popup.recorder.stop()
                }
            }

            Rectangle {
                visible: lastVideo.visible
                width: parent.width; height: 1
                color: Appearance.divider
            }
            Item {
                id: lastVideo
                visible: !popup.recorder.active && popup.recorder.last !== ""
                width: parent.width; height: 28
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    x: 4; width: videoActions.x - 12
                    text: Language.tr("Último vídeo", "Last video")
                    color: Theme.muted
                    elide: Text.ElideRight
                    font.family: Appearance.uiFont; font.pixelSize: 12
                }
                Row {
                    id: videoActions
                    anchors.right: parent.right
                    spacing: 6
                    ChoiceChip {
                        text: Language.tr("Ver", "View")
                        onClicked: { popup.visible = false; popup.recorder.view(); }
                    }
                    ChoiceChip {
                        text: Language.tr("Abrir carpeta", "Open folder")
                        onClicked: { popup.visible = false; popup.recorder.reveal(); }
                    }
                }
            }
        }
    }
}
