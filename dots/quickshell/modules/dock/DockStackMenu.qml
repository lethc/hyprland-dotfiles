pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import "../../core"
import "../../widgets"

// Right-click menu of the folder stack, after the macOS one: sort order, look
// of the dock tile, view, and which folder the stack shows.
PopupWindow {
    id: menu

    required property var dockWindow
    readonly property var stack: dockWindow.stack
    property bool foldersOpen: false
    property point sourcePoint: Qt.point(0, 0)
    readonly property real childWidth: 196
    readonly property real mainWidth: 250
    readonly property real extraWidth: foldersOpen ? childWidth + 3 : 0
    readonly property real rootX: Math.max(8, Math.min(sourcePoint.x - mainWidth / 2, dockWindow.width - mainWidth - 8))
    readonly property bool growLeft: dockWindow.horizontal ? rootX + mainWidth + childWidth + 11 > dockWindow.width : DockConfig.position === "right"
    readonly property var rows: {
        const choices = (title, key, current, values) => [{type: "label", text: title}].concat(values.map(value => ({
                        type: "choice",
                        key: key,
                        value: value[0],
                        text: value[1],
                        checked: current === value[0]
                    })));
        return [{type: "header", text: stack.current.name}].concat(choices(Language.tr("Ordenar por", "Sort by"), "sort", DockConfig.stackSort, [
                ["name", Language.tr("Nombre", "Name")],
                ["added", Language.tr("Fecha de incorporación", "Date added")],
                ["modified", Language.tr("Fecha de modificación", "Date modified")],
                ["created", Language.tr("Fecha de creación", "Date created")],
                ["kind", Language.tr("Tipo", "Kind")]
            ]), choices(Language.tr("Mostrar como", "Display as"), "display", DockConfig.stackDisplay, [
                ["folder", Language.tr("Carpeta", "Folder")],
                ["stack", Language.tr("Pila", "Stack")]
            ]), choices(Language.tr("Ver contenido como", "View content as"), "view", DockConfig.stackView, [
                ["fan", DockConfig.horizontal ? Language.tr("Abanico", "Fan") : Language.tr("Abanico (solo con el dock abajo)", "Fan (bottom dock only)")],
                ["grid", Language.tr("Cuadrícula", "Grid")],
                ["list", Language.tr("Lista", "List")],
                ["auto", Language.tr("Automático", "Automatic")]
            ]), [
                {type: "separator"},
                {type: "folders", text: Language.tr("Carpeta: ", "Folder: ") + stack.current.name},
                {type: "open", text: Language.tr("Abrir «", "Open “") + stack.current.name + Language.tr("»", "”")}
            ]);
    }
    readonly property int mainHeight: rows.reduce((height, row) => height + rowHeight(row.type), 12) + (DockConfig.error ? 42 : 0)

    function rowHeight(type) {
        return type === "label" ? 21 : type === "separator" ? 9 : 24;
    }
    function open(source) {
        sourcePoint = source.mapToItem(dockWindow.contentItem, source.width / 2, source.height / 2);
        foldersOpen = false;
        visible = true;
    }
    function commit(action) {
        visible = false;
        Qt.callLater(action);
    }
    function run(row) {
        if (row.type === "choice") {
            commit(() => DockConfig.setStack(row.key, row.value));
        } else if (row.type === "folders") {
            foldersOpen = true;
        } else if (row.type === "open") {
            commit(() => dockWindow.state.openFolder(DockConfig.stackFolder));
        }
    }
    function chooseFolder(id) {
        // Switching folders shows its latest files right away.
        commit(() => {
            DockConfig.setStack("folder", id);
            menu.dockWindow.openStack();
        });
    }

    anchor.rect.x: dockWindow.horizontal ? rootX - (growLeft ? extraWidth : 0) : DockConfig.position === "left" ? dockWindow.bodyX + dockWindow.bodyWidth + 8 : dockWindow.bodyX - implicitWidth - 8
    anchor.rect.y: dockWindow.horizontal ? dockWindow.bodyY - implicitHeight - 8 : Math.max(8, Math.min(sourcePoint.y - implicitHeight / 2, dockWindow.height - implicitHeight - 8))
    anchor.window: dockWindow
    color: "transparent"
    grabFocus: true
    implicitHeight: mainHeight
    implicitWidth: mainWidth + extraWidth
    visible: false

    onVisibleChanged: if (!visible)
        foldersOpen = false

    MenuSurface {
        height: menu.mainHeight
        legacyRadius: 12
        width: menu.mainWidth
        x: menu.growLeft ? menu.extraWidth : 0

        Column {
            width: parent.width - 12
            x: 6
            y: 6

            Repeater {
                model: menu.rows

                Item {
                    id: row

                    required property var modelData
                    readonly property bool actionable: ["choice", "folders", "open"].includes(modelData.type)
                    readonly property bool highlighted: actionable && (mouse.containsMouse || modelData.type === "folders" && menu.foldersOpen)

                    height: menu.rowHeight(modelData.type)
                    width: parent.width

                    Rectangle {
                        anchors.fill: parent
                        color: row.highlighted ? Theme.accent : "transparent"
                        radius: DesktopStyle.i3 ? 0 : 4
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        color: Appearance.divider
                        height: 1
                        visible: row.modelData.type === "separator"
                        width: parent.width - 16
                        x: 8
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        color: Appearance.menuInk(row.highlighted, row.highlighted ? Theme.onAccent : Theme.text)
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 15
                        text: "check"
                        visible: !!row.modelData.checked
                        x: 5
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        color: Appearance.menuInk(row.highlighted, row.highlighted ? Theme.onAccent : row.actionable ? Theme.text : Theme.muted)
                        elide: Text.ElideRight
                        font.family: Appearance.uiFont
                        font.pixelSize: row.actionable ? 12 : 11
                        text: row.modelData.text || ""
                        textFormat: Text.PlainText
                        width: parent.width - x - 18
                        x: row.modelData.type === "choice" || row.actionable ? 27 : 8
                    }
                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: 7
                        anchors.verticalCenter: parent.verticalCenter
                        color: Appearance.menuInk(row.highlighted, row.highlighted ? Theme.onAccent : Theme.muted)
                        font.family: Appearance.uiFont
                        font.pixelSize: 16
                        text: menu.growLeft ? "‹" : "›"
                        visible: row.modelData.type === "folders"
                    }
                    MouseArea {
                        id: mouse

                        anchors.fill: parent
                        enabled: row.actionable && (row.modelData.type !== "choice" || DockConfig.ready)
                        hoverEnabled: true

                        onClicked: menu.run(row.modelData)
                        onEntered: {
                            if (row.modelData.type === "folders")
                                branchDelay.restart();
                            else
                                menu.foldersOpen = false;
                        }
                        onExited: branchDelay.stop()

                        Timer {
                            id: branchDelay

                            interval: 160

                            onTriggered: if (mouse.containsMouse)
                                menu.foldersOpen = true
                        }
                    }
                }
            }
            Text {
                color: Theme.red
                font.family: Appearance.uiFont
                font.pixelSize: 11
                leftPadding: 6
                text: DockConfig.error
                visible: text.length > 0
                width: parent.width - 12
                wrapMode: Text.Wrap
            }
        }
    }
    MenuSurface {
        height: menu.stack.choices.length * 24 + 12
        legacyRadius: 12
        visible: menu.foldersOpen
        width: menu.childWidth
        x: menu.growLeft ? 0 : menu.mainWidth + 3
        y: Math.max(0, menu.mainHeight - height)

        Column {
            width: parent.width - 12
            x: 6
            y: 6

            Repeater {
                model: menu.stack.choices

                Rectangle {
                    id: choice

                    required property var modelData

                    color: hover.containsMouse ? Theme.accent : "transparent"
                    height: 24
                    radius: DesktopStyle.i3 ? 0 : 4
                    width: parent.width

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        color: Appearance.menuInk(hover.containsMouse, hover.containsMouse ? Theme.onAccent : Theme.text)
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 15
                        text: "check"
                        visible: DockConfig.stackFolder === choice.modelData.id
                        x: 4
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        color: Appearance.menuInk(hover.containsMouse, hover.containsMouse ? Theme.onAccent : Theme.text)
                        elide: Text.ElideRight
                        font.family: Appearance.uiFont
                        font.pixelSize: 12
                        text: choice.modelData.name
                        textFormat: Text.PlainText
                        width: parent.width - 32
                        x: 26
                    }
                    MouseArea {
                        id: hover

                        anchors.fill: parent
                        enabled: DockConfig.ready
                        hoverEnabled: true

                        onClicked: menu.chooseFolder(choice.modelData.id)
                    }
                }
            }
        }
    }
}
