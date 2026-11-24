pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Controls
import "../core"
import "../widgets"

PanelWindow {
    id: guide

    required property var barWindow
    property var groups: []
    property string error: ""
    readonly property var sections: {
        const query = search.text.trim().toLocaleLowerCase();
        return groups.map(group => ({
                    category: Language.t(group.category),
                    items: group.items.filter(item => !query || [Language.t(group.category), Language.shortcut(item.action), Language.shortcut(item.shortcut)].join(" ").toLocaleLowerCase().includes(query))
                })).filter(group => group.items.length > 0);
    }
    readonly property int total: groups.reduce((sum, group) => sum + group.items.length, 0)

    screen: barWindow.screen
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell-shortcuts"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    visible: false
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    onVisibleChanged: if (visible) {
        search.text = "";
        error = "";
        groups = [];
        if (!probe.running)
            probe.running = true;
        search.forceActiveFocus();
    }
    Process {
        id: probe
        command: ["python3", Paths.script("hypr-shortcuts.py")]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text);
                    guide.groups = result.groups || [];
                    guide.error = result.error || "";
                } catch (e) {
                    guide.error = Language.t("No se pudo leer la lista de atajos.");
                }
            }
        }
        onExited: (exitCode, exitStatus) => {
            if ((exitCode !== 0 || exitStatus !== 0) && !guide.error)
                guide.error = Language.t("No se pudieron consultar los atajos de Hyprland.");
        }
    }
    MouseArea {
        anchors.fill: parent
        onClicked: guide.visible = false
    }
    GlassSurface {
        id: dialog
        anchors.centerIn: parent
        width: Math.min(880, guide.screen.width - 48)
        height: Math.min(730, guide.screen.height - Appearance.barHeight - 140)
        radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 6 : 20)
        Keys.onEscapePressed: guide.visible = false
        MouseArea {
            anchors.fill: parent
        }
        Text {
            x: 22
            y: 18
            text: Language.t("Atajos de Hyprland")
            color: Theme.text
            font.family: Appearance.uiFont
            font.pixelSize: 20
        }
        ChoiceChip {
            anchors.right: parent.right
            anchors.rightMargin: 16
            y: 17
            width: 28
            text: "×"
            onClicked: guide.visible = false
        }
        Text {
            x: 22
            y: 48
            text: probe.running ? Language.t("Leyendo configuración activa…") : guide.total + Language.t(" atajos · Super es la tecla Windows · Esc para cerrar")
            color: Theme.muted
            font.family: Appearance.uiFont
            font.pixelSize: 12
        }
        Rectangle {
            id: field
            x: 22
            y: 76
            width: parent.width - 44
            height: 34
            radius: DesktopStyle.i3 ? 0 : 12
            color: Appearance.control
            border.width: 0
            border.color: search.activeFocus ? Theme.accent : Appearance.hairline
            Text {
                x: 10
                anchors.verticalCenter: parent.verticalCenter
                text: Language.t("Buscar acción, combinación o categoría…")
                color: Theme.muted
                visible: !search.text.length
                font.family: Appearance.uiFont
                font.pixelSize: 13
            }
            TextInput {
                id: search
                anchors.fill: parent
                anchors.margins: 9
                color: Theme.text
                font.family: Appearance.uiFont
                font.pixelSize: 13
                clip: true
                selectByMouse: true
                Keys.onEscapePressed: guide.visible = false
                Keys.onDownPressed: list.flick(0, -450)
                Keys.onUpPressed: list.flick(0, 450)
                onTextChanged: list.contentY = 0
            }
        }
        Flickable {
            id: list
            x: 22
            y: 124
            width: dialog.width - 44
            height: dialog.height - y - 18
            contentWidth: width
            contentHeight: content.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {
                policy: ScrollBar.AsNeeded
            }
            Column {
                id: content
                width: list.width - 12
                spacing: 18
                Repeater {
                    model: guide.sections
                    Column {
                        id: section
                        required property var modelData
                        width: content.width
                        spacing: 3
                        Text {
                            text: Language.t(section.modelData.category)
                            color: Theme.muted
                            font.family: Appearance.uiFont
                            font.pixelSize: 13
                            font.bold: true
                            height: 28
                            verticalAlignment: Text.AlignVCenter
                        }
                        Repeater {
                            model: section.modelData.items
                            Rectangle {
                                id: row
                                required property var modelData
                                required property int index
                                width: section.width
                                height: Math.max(32, action.implicitHeight + 12, shortcut.implicitHeight + 12)
                                radius: DesktopStyle.i3 ? 0 : 4
                                color: index % 2 === 0 ? Appearance.hover : "transparent"
                                Text {
                                    id: action
                                    x: 10
                                    y: 6
                                    width: parent.width * 0.57 - 20
                                    text: Language.shortcut(row.modelData.action)
                                    color: Theme.text
                                    font.family: Appearance.uiFont
                                    font.pixelSize: 12
                                    wrapMode: Text.Wrap
                                    textFormat: Text.PlainText
                                }
                                Text {
                                    id: shortcut
                                    x: parent.width * 0.57
                                    y: 6
                                    width: parent.width - x - 10
                                    text: Language.shortcut(row.modelData.shortcut)
                                    color: Theme.text
                                    font.family: Appearance.uiFont
                                    font.pixelSize: 12
                                    horizontalAlignment: Text.AlignRight
                                    wrapMode: Text.Wrap
                                    textFormat: Text.PlainText
                                }
                            }
                        }
                    }
                }
                Text {
                    width: parent.width
                    visible: !!guide.error || (!probe.running && guide.sections.length === 0)
                    text: guide.error || Language.t("No hay atajos que coincidan con la búsqueda.")
                    color: guide.error ? Theme.red : Theme.muted
                    font.family: Appearance.uiFont
                    font.pixelSize: 13
                    wrapMode: Text.Wrap
                }
            }
        }
    }
}
